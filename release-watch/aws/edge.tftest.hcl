mock_provider "aws" {
  mock_data "aws_lb" {
    defaults = {
      arn      = "arn:aws:elasticloadbalancing:ap-south-1:123456789012:loadbalancer/app/release/abcdef1234567890"
      dns_name = "edge.example.org"
      zone_id  = "ZEDGE"
    }
  }
  mock_data "aws_route53_zone" {
    defaults = { zone_id = "ZPUBLIC" }
  }
}
variables {
  waf_log_group_arn = "arn:aws:logs:ap-south-1:123456789012:log-group:aws-waf-logs-watch"
  domain   = "example.org"
  alb_name = "release"
}
run "dev" {
  command = plan
  variables {
    environment             = "dev"
    enable_account_controls = false
  }
  assert {
    condition     = aws_route53_record.release.name == "release-dev.example.org" && one([for rule in aws_wafv2_web_acl.edge.rule : rule.statement[0].rate_based_statement[0].limit if rule.name == "per-ip"]) == 100
    error_message = "Unexpected DNS or IP limit."
  }
  assert {
    condition     = length(aws_guardduty_detector.regional) == length(aws_securityhub_account.regional) && length(aws_securityhub_account.regional) == 0
    error_message = "Wrong control ownership."
  }
}
run "staging" {
  command = plan
  variables {
    environment             = "staging"
    enable_account_controls = false
  }
  assert {
    condition     = aws_route53_record.release.name == "release-staging.example.org" && one([for rule in aws_wafv2_web_acl.edge.rule : rule.statement[0].rate_based_statement[0].limit if rule.name == "per-ip"]) == 500
    error_message = "Unexpected DNS or IP limit."
  }
  assert {
    condition     = length(aws_guardduty_detector.regional) == length(aws_securityhub_account.regional) && length(aws_securityhub_account.regional) == 0
    error_message = "Wrong control ownership."
  }
}
run "prod" {
  command = plan
  variables {
    environment             = "prod"
    enable_account_controls = true
  }
  assert {
    condition     = aws_route53_record.release.name == "release-prod.example.org" && one([for rule in aws_wafv2_web_acl.edge.rule : rule.statement[0].rate_based_statement[0].limit if rule.name == "per-ip"]) == 2000
    error_message = "Unexpected DNS or IP limit."
  }
  assert {
    condition     = length(aws_guardduty_detector.regional) == length(aws_securityhub_account.regional) && length(aws_securityhub_account.regional) == 1
    error_message = "Wrong control ownership."
  }
}
