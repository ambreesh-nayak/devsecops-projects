# Detection: Amazon GuardDuty watches for threats, AWS Security Hub checks the account against
# the AWS Foundational Security Best Practices standard. Both send findings to EventBridge,
# which hands the serious ones to the same remediation function.

resource "aws_guardduty_detector" "main" {
  #checkov:skip=CKV2_AWS_3:single-account lab; an AWS Organization would add aws_guardduty_organization_configuration
  enable                       = true
  finding_publishing_frequency = "FIFTEEN_MINUTES"
}

# Also watch S3 data events, so public or unusual bucket access raises a finding.
resource "aws_guardduty_detector_feature" "s3" {
  detector_id = aws_guardduty_detector.main.id
  name        = "S3_DATA_EVENTS"
  status      = "ENABLED"
}

resource "aws_securityhub_account" "main" {
  enable_default_standards  = false
  control_finding_generator = "SECURITY_CONTROL" # one finding per control, across standards
  auto_enable_controls      = true
}

resource "aws_securityhub_standards_subscription" "foundational" {
  standards_arn = "arn:aws:securityhub:${var.region}::standards/aws-foundational-security-best-practices/v/1.0.0"
  depends_on    = [aws_securityhub_account.main]
}

# GuardDuty severity runs from 1 to 10; 7 and above is "High".
resource "aws_cloudwatch_event_rule" "guardduty_high" {
  name        = "${var.name}-guardduty-high"
  description = "High severity GuardDuty findings"
  event_pattern = jsonencode({
    source      = ["aws.guardduty"]
    detail-type = ["GuardDuty Finding"]
    detail = {
      severity = [{ numeric = [">=", var.guardduty_min_severity] }]
    }
  })
}

# Only failed controls the function knows how to fix, and only new ones, so it is not
# called again for a finding that is already being handled.
resource "aws_cloudwatch_event_rule" "securityhub_fixable" {
  name        = "${var.name}-securityhub-fixable"
  description = "Failed Security Hub controls that the function can fix"
  event_pattern = jsonencode({
    source      = ["aws.securityhub"]
    detail-type = ["Security Hub Findings - Imported"]
    detail = {
      findings = {
        Compliance = {
          Status            = ["FAILED"]
          SecurityControlId = ["EC2.13", "EC2.14", "EC2.19", "S3.2", "S3.3", "S3.8"]
        }
        Workflow    = { Status = ["NEW"] }
        RecordState = ["ACTIVE"]
      }
    }
  })
}

locals {
  finding_rules = {
    guardduty   = aws_cloudwatch_event_rule.guardduty_high
    securityhub = aws_cloudwatch_event_rule.securityhub_fixable
  }
}

resource "aws_cloudwatch_event_target" "findings" {
  for_each = local.finding_rules
  rule     = each.value.name
  arn      = aws_lambda_function.remediate.arn
}

resource "aws_lambda_permission" "findings" {
  for_each      = local.finding_rules
  statement_id  = "AllowEventBridge-${each.key}"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.remediate.function_name
  principal     = "events.amazonaws.com"
  source_arn    = each.value.arn
}
