"""Tests run against moto, an in-memory fake of AWS. No account and no cost."""
import json
import os
import sys

import boto3
import pytest
from moto import mock_aws

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "lambda"))

import remediate  # noqa: E402


@pytest.fixture
def aws(monkeypatch):
    for name in ("AWS_ACCESS_KEY_ID", "AWS_SECRET_ACCESS_KEY", "AWS_SESSION_TOKEN"):
        monkeypatch.setenv(name, "testing")
    monkeypatch.setenv("AWS_DEFAULT_REGION", "ap-south-1")
    monkeypatch.delenv("DRY_RUN", raising=False)
    with mock_aws():
        sns = boto3.client("sns")
        sqs = boto3.client("sqs")
        topic = sns.create_topic(Name="alerts")["TopicArn"]
        queue = sqs.create_queue(QueueName="inbox")["QueueUrl"]
        arn = sqs.get_queue_attributes(QueueUrl=queue, AttributeNames=["QueueArn"])
        sns.subscribe(TopicArn=topic, Protocol="sqs", Endpoint=arn["Attributes"]["QueueArn"])
        monkeypatch.setenv("TOPIC_ARN", topic)

        def alerts():
            messages = sqs.receive_message(QueueUrl=queue, MaxNumberOfMessages=10)
            return [json.loads(json.loads(m["Body"])["Message"])
                    for m in messages.get("Messages", [])]

        yield alerts


def security_group(permissions, tags=None):
    ec2 = boto3.client("ec2")
    group_id = ec2.create_security_group(GroupName="web", Description="test")["GroupId"]
    ec2.authorize_security_group_ingress(GroupId=group_id, IpPermissions=permissions)
    if tags:
        ec2.create_tags(Resources=[group_id], Tags=tags)
    return group_id


def open_port(port, to_port=None, cidr="0.0.0.0/0"):
    return {"IpProtocol": "tcp", "FromPort": port, "ToPort": to_port or port,
            "IpRanges": [{"CidrIp": cidr}]}


def cidrs(group_id):
    group = boto3.client("ec2").describe_security_groups(GroupIds=[group_id])
    found = []
    for rule in group["SecurityGroups"][0]["IpPermissions"]:
        found += [r["CidrIp"] for r in rule.get("IpRanges", [])]
        found += [r["CidrIpv6"] for r in rule.get("Ipv6Ranges", [])]
    return sorted(found)


def event(name, **request):
    return {"detail": {"eventName": name, "requestParameters": request}}


def ingress_event(group_id):
    return event("AuthorizeSecurityGroupIngress", groupId=group_id)


def test_ssh_open_to_the_world_is_removed_and_reported(aws):
    group = security_group([open_port(22)])

    result = remediate.handler(ingress_event(group), None)

    assert result["action"] == "removed"
    assert cidrs(group) == []
    assert aws()[0]["resource"] == group


def test_public_https_is_left_alone(aws):
    group = security_group([open_port(443)])

    result = remediate.handler(ingress_event(group), None)

    assert result["action"] == "none"
    assert cidrs(group) == ["0.0.0.0/0"]
    assert aws() == []


def test_only_the_world_rule_is_removed_and_the_office_address_stays(aws):
    rule = open_port(22)
    rule["IpRanges"].append({"CidrIp": "203.0.113.10/32"})
    group = security_group([rule])

    remediate.handler(ingress_event(group), None)

    assert cidrs(group) == ["203.0.113.10/32"]


def test_ipv6_world_rule_is_removed(aws):
    group = security_group([{"IpProtocol": "tcp", "FromPort": 3389, "ToPort": 3389,
                             "Ipv6Ranges": [{"CidrIpv6": "::/0"}]}])

    remediate.handler(ingress_event(group), None)

    assert cidrs(group) == []


@pytest.mark.parametrize("rule", [
    {"IpProtocol": "-1", "IpRanges": [{"CidrIp": "0.0.0.0/0"}]},
    open_port(20, to_port=25),
    open_port(5432),
], ids=["all-traffic", "range-containing-22", "postgres"])
def test_other_dangerous_rules_are_removed(aws, rule):
    group = security_group([rule])

    remediate.handler(ingress_event(group), None)

    assert cidrs(group) == []


def test_dry_run_reports_but_changes_nothing(aws, monkeypatch):
    monkeypatch.setenv("DRY_RUN", "true")
    group = security_group([open_port(22)])

    result = remediate.handler(ingress_event(group), None)

    assert result["action"] == "dry-run"
    assert cidrs(group) == ["0.0.0.0/0"]
    assert aws()[0]["action"] == "dry-run"


def test_exempt_tag_is_respected_but_still_reported(aws):
    group = security_group([open_port(22)],
                           tags=[{"Key": "auto-remediation", "Value": "exempt"}])

    result = remediate.handler(ingress_event(group), None)

    assert result["action"] == "exempt"
    assert cidrs(group) == ["0.0.0.0/0"]
    assert aws()[0]["action"] == "exempt"


def bucket(tags=None):
    s3 = boto3.client("s3")
    s3.create_bucket(Bucket="reports",
                     CreateBucketConfiguration={"LocationConstraint": "ap-south-1"})
    if tags:
        s3.put_bucket_tagging(Bucket="reports", Tagging={"TagSet": tags})
    return "reports"


def block_settings(name):
    try:
        config = boto3.client("s3").get_public_access_block(Bucket=name)
    except boto3.client("s3").exceptions.ClientError:
        return {}
    return config["PublicAccessBlockConfiguration"]


@pytest.mark.parametrize("change", [
    "PutBucketAcl", "PutBucketPolicy", "DeleteBucketPublicAccessBlock",
    "PutBucketPublicAccessBlock",
])
def test_bucket_gets_public_access_blocked(aws, change):
    name = bucket()

    result = remediate.handler(event(change, bucketName=name), None)

    assert result["action"] == "blocked"
    assert block_settings(name) == {"BlockPublicAcls": True, "IgnorePublicAcls": True,
                                    "BlockPublicPolicy": True, "RestrictPublicBuckets": True}
    assert aws()[0]["resource"] == name


def test_bucket_that_is_already_blocked_raises_no_alert(aws):
    name = bucket()
    remediate.handler(event("PutBucketAcl", bucketName=name), None)
    aws()

    result = remediate.handler(event("PutBucketAcl", bucketName=name), None)

    assert result["action"] == "none"
    assert aws() == []


def test_exempt_bucket_is_left_public(aws):
    name = bucket(tags=[{"Key": "auto-remediation", "Value": "exempt"}])

    result = remediate.handler(event("PutBucketAcl", bucketName=name), None)

    assert result["action"] == "exempt"
    assert block_settings(name) == {}


def test_a_call_that_failed_is_ignored(aws):
    detail = ingress_event("sg-does-not-exist")
    detail["detail"]["errorCode"] = "Client.UnauthorizedOperation"

    assert remediate.handler(detail, None)["action"] == "none"


def test_unrelated_event_is_ignored(aws):
    assert remediate.handler(event("RunInstances"), None)["action"] == "none"


# --- GuardDuty and Security Hub findings -------------------------------------------------

def guardduty(kind, resource, severity=8.0):
    return {"detail-type": "GuardDuty Finding",
            "detail": {"type": kind, "severity": severity, "resource": resource}}


def security_hub(control, resource_arn, status="FAILED"):
    finding = {"Compliance": {"Status": status, "SecurityControlId": control},
               "Resources": [{"Id": resource_arn}]}
    return {"detail-type": "Security Hub Findings - Imported",
            "detail": {"findings": [finding]}}


def test_guardduty_public_bucket_finding_blocks_the_bucket(aws):
    name = bucket()

    finding = guardduty("Policy:S3/BucketAnonymousAccessGranted",
                        {"s3BucketDetails": [{"name": name}]})

    result = remediate.handler(finding, None)

    assert result["action"] == "blocked"
    assert block_settings(name)["BlockPublicPolicy"] is True


def test_guardduty_finding_it_cannot_fix_is_sent_as_an_alert(aws):
    finding = guardduty("UnauthorizedAccess:EC2/SSHBruteForce",
                        {"resourceType": "Instance",
                         "instanceDetails": {"instanceId": "i-0abc"}})

    result = remediate.handler(finding, None)

    assert result["action"] == "alerted"
    alert = aws()[0]
    assert alert["resource"] == "i-0abc"
    assert "SSHBruteForce" in alert["finding"]


def test_security_hub_ssh_control_removes_the_rule(aws):
    group = security_group([open_port(22)])
    arn = f"arn:aws:ec2:ap-south-1:123456789012:security-group/{group}"

    [result] = remediate.handler(security_hub("EC2.13", arn), None)

    assert result["action"] == "removed"
    assert cidrs(group) == []


def test_security_hub_bucket_control_blocks_public_access(aws):
    name = bucket()

    [result] = remediate.handler(security_hub("S3.8", f"arn:aws:s3:::{name}"), None)

    assert result["action"] == "blocked"


def test_security_hub_passed_finding_is_ignored(aws):
    group = security_group([open_port(22)])
    arn = f"arn:aws:ec2:ap-south-1:123456789012:security-group/{group}"

    [result] = remediate.handler(security_hub("EC2.13", arn, status="PASSED"), None)

    assert result["action"] == "none"
    assert cidrs(group) == ["0.0.0.0/0"]


def test_security_hub_control_it_does_not_fix_is_ignored(aws):
    [result] = remediate.handler(security_hub("IAM.6", "arn:aws:iam::123456789012:root"), None)

    assert result["action"] == "none"
    assert aws() == []
