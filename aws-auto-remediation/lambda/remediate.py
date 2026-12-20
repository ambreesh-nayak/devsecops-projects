"""Undo dangerous AWS changes as soon as they happen.

EventBridge sends three kinds of events to this function:

* CloudTrail API calls, the moment someone changes a security group or a bucket
* Amazon GuardDuty findings of high severity
* AWS Security Hub findings from the Foundational Security Best Practices controls below

It fixes two things:

* a security group rule that opens an admin or database port to the whole internet is removed
* a bucket that could be made public gets S3 Block Public Access turned on

A finding it cannot fix (for example a compromised instance) is still sent as an alert.

Every fix is reported to an SNS topic. ``DRY_RUN=true`` reports without changing anything, and a
resource tagged ``auto-remediation=exempt`` is reported but left as it is.
"""
import json
import logging
import os

import boto3
from botocore.exceptions import ClientError

log = logging.getLogger()
log.setLevel(logging.INFO)

SENSITIVE_PORTS = (22, 3389, 3306, 5432, 6379, 9200, 27017)
BUCKET_EVENTS = (
    "PutBucketAcl",
    "PutBucketPolicy",
    "PutBucketPublicAccessBlock",
    "DeleteBucketPublicAccessBlock",
)
BLOCK_ALL = {
    "BlockPublicAcls": True,
    "IgnorePublicAcls": True,
    "BlockPublicPolicy": True,
    "RestrictPublicBuckets": True,
}
EXEMPT_TAG = {"Key": "auto-remediation", "Value": "exempt"}

# GuardDuty finding types that mean "this bucket can be read by anyone".
GUARDDUTY_PUBLIC_BUCKET = (
    "Policy:S3/BucketBlockPublicAccessDisabled",
    "Policy:S3/BucketAnonymousAccessGranted",
    "Policy:S3/BucketPublicAccessGranted",
    "Policy:S3/AccountBlockPublicAccessDisabled",
)
# Security Hub control IDs this function can fix, and what fixes them.
SECURITY_HUB_FIXES = {
    "EC2.13": "security-group",  # SSH open to 0.0.0.0/0
    "EC2.14": "security-group",  # RDP open to 0.0.0.0/0
    "EC2.19": "security-group",  # high-risk ports open without restriction
    "S3.2": "bucket",            # bucket allows public read
    "S3.3": "bucket",            # bucket allows public write
    "S3.8": "bucket",            # bucket-level Block Public Access is off
}


def handler(event, context):
    kind = event.get("detail-type")
    if kind == "GuardDuty Finding":
        return handle_guardduty(event["detail"])
    if kind == "Security Hub Findings - Imported":
        return [handle_security_hub(finding) for finding in event["detail"].get("findings", [])]
    return handle_api_call(event)


def handle_api_call(event):
    detail = event.get("detail", {})
    if detail.get("errorCode"):  # the call was refused, so nothing changed
        return {"action": "none"}

    name = detail.get("eventName")
    request = detail.get("requestParameters") or {}
    if name == "AuthorizeSecurityGroupIngress" and request.get("groupId"):
        return fix_security_group(request["groupId"])
    if name in BUCKET_EVENTS and request.get("bucketName"):
        return fix_bucket(request["bucketName"])
    return {"action": "none"}


def handle_guardduty(finding):
    kind = finding.get("type", "")
    resource = finding.get("resource", {})
    buckets = resource.get("s3BucketDetails") or []
    if kind in GUARDDUTY_PUBLIC_BUCKET and buckets:
        return fix_bucket(buckets[0]["name"])
    # Nothing safe to undo automatically: tell a person, with enough to start.
    target = (resource.get("instanceDetails", {}).get("instanceId")
              or resource.get("accessKeyDetails", {}).get("userName")
              or resource.get("resourceType", "unknown"))
    return report(target, f"GuardDuty {kind} (severity {finding.get('severity')})", "alerted")


def handle_security_hub(finding):
    if finding.get("Compliance", {}).get("Status") != "FAILED":
        return {"action": "none"}
    control = (finding.get("Compliance", {}).get("SecurityControlId")
               or finding.get("ProductFields", {}).get("ControlId"))
    fix = SECURITY_HUB_FIXES.get(control)
    resources = finding.get("Resources") or [{}]
    arn = resources[0].get("Id", "")
    if fix == "security-group" and "security-group/" in arn:
        return fix_security_group(arn.rsplit("/", 1)[-1])
    if fix == "bucket" and arn.startswith("arn:aws:s3:::"):
        return fix_bucket(arn.removeprefix("arn:aws:s3:::"))
    return {"action": "none"}


def opens_sensitive_port(rule):
    if rule["IpProtocol"] == "-1":  # all traffic
        return True
    if rule["IpProtocol"] not in ("tcp", "6"):
        return False
    return any(rule["FromPort"] <= port <= rule["ToPort"] for port in SENSITIVE_PORTS)


def world_part(rule):
    """Return only the internet-wide part of a rule, so that other addresses survive."""
    ipv4 = [r for r in rule.get("IpRanges", []) if r["CidrIp"] == "0.0.0.0/0"]
    ipv6 = [r for r in rule.get("Ipv6Ranges", []) if r["CidrIpv6"] == "::/0"]
    if not (ipv4 or ipv6):
        return None
    part = {key: rule[key] for key in ("IpProtocol", "FromPort", "ToPort") if key in rule}
    return dict(part, IpRanges=ipv4, Ipv6Ranges=ipv6)


def fix_security_group(group_id):
    # Read the live rules instead of trusting the request inside the event.
    ec2 = boto3.client("ec2")
    group = ec2.describe_security_groups(GroupIds=[group_id])["SecurityGroups"][0]
    bad = [part for rule in group["IpPermissions"]
           if opens_sensitive_port(rule) and (part := world_part(rule))]
    if not bad:
        return {"action": "none"}

    exempt = EXEMPT_TAG in group.get("Tags", [])
    action = decide(exempt, "removed")
    if action == "removed":
        ec2.revoke_security_group_ingress(GroupId=group_id, IpPermissions=bad)
    return report(group_id, "sensitive port open to the internet", action)


def fix_bucket(name):
    s3 = boto3.client("s3")
    try:
        current = s3.get_public_access_block(Bucket=name)["PublicAccessBlockConfiguration"]
    except ClientError as error:
        if error.response["Error"]["Code"] != "NoSuchPublicAccessBlockConfiguration":
            raise
        current = {}
    if current == BLOCK_ALL:
        return {"action": "none"}

    action = decide(EXEMPT_TAG in bucket_tags(s3, name), "blocked")
    if action == "blocked":
        s3.put_public_access_block(Bucket=name, PublicAccessBlockConfiguration=BLOCK_ALL)
    return report(name, "bucket could be made public", action)


def bucket_tags(s3, name):
    try:
        return s3.get_bucket_tagging(Bucket=name)["TagSet"]
    except ClientError as error:
        if error.response["Error"]["Code"] != "NoSuchTagSet":
            raise
        return []


def decide(exempt, fix):
    if exempt:
        return "exempt"
    if os.environ.get("DRY_RUN", "false").lower() == "true":
        return "dry-run"
    return fix


def report(resource, finding, action):
    result = {"resource": resource, "finding": finding, "action": action}
    log.info(json.dumps(result))
    boto3.client("sns").publish(
        TopicArn=os.environ["TOPIC_ARN"],
        Subject=f"Security auto-remediation: {action}",
        Message=json.dumps(result),
    )
    return result
