terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = var.region
}

variable "region" {
  type    = string
  default = "ap-south-1"
}
variable "environment" {
  type = string
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Unknown environment."
  }
}
variable "alb_name" { type = string }
variable "domain" { type = string }
variable "enable_account_controls" {
  type    = bool
  default = false
}

locals {
  name  = "release-${var.environment}"
  limit = { dev = 100, staging = 500, prod = 2000 }[var.environment]
}

data "aws_lb" "edge" { name = var.alb_name }
data "aws_route53_zone" "public" {
  name         = var.domain
  private_zone = false
}

resource "aws_guardduty_detector" "regional" {
  count                        = var.enable_account_controls ? 1 : 0
  enable                       = true
  finding_publishing_frequency = "FIFTEEN_MINUTES"
}

resource "aws_securityhub_account" "regional" {
  count                    = var.enable_account_controls ? 1 : 0
  enable_default_standards = true
}

resource "aws_wafv2_web_acl" "edge" {
  name  = local.name
  scope = "REGIONAL"
  default_action {
    allow {}
  }
  rule {
    name     = "known-bad-inputs"
    priority = 0
    override_action {
      none {}
    }
    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesKnownBadInputsRuleSet"
        vendor_name = "AWS"
      }
    }
    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${local.name}-bad-inputs"
      sampled_requests_enabled   = false
    }
  }
  rule {
    name     = "per-ip"
    priority = 1
    action {
      block {}
    }
    statement {
      rate_based_statement {
        limit              = local.limit
        aggregate_key_type = "IP"
      }
    }
    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${local.name}-blocked"
      sampled_requests_enabled   = false
    }
  }
  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = local.name
    sampled_requests_enabled   = false
  }
}

resource "aws_wafv2_web_acl_association" "edge" {
  resource_arn = data.aws_lb.edge.arn
  web_acl_arn  = aws_wafv2_web_acl.edge.arn
}

resource "aws_route53_record" "release" {
  zone_id = data.aws_route53_zone.public.zone_id
  name    = "${local.name}.${var.domain}"
  type    = "A"
  alias {
    name                   = data.aws_lb.edge.dns_name
    zone_id                = data.aws_lb.edge.zone_id
    evaluate_target_health = true
  }
  depends_on = [aws_wafv2_web_acl_association.edge]
}

resource "aws_guardduty_organization_configuration" "regional" {
  count                            = var.enable_account_controls ? 1 : 0
  detector_id                      = aws_guardduty_detector.regional[0].id
  auto_enable_organization_members = "NEW"
}

variable "waf_log_group_arn" {
  description = "ARN of an existing encrypted aws-waf-logs- log group without the wildcard suffix."
  type        = string
}

resource "aws_wafv2_web_acl_logging_configuration" "edge" {
  resource_arn            = aws_wafv2_web_acl.edge.arn
  log_destination_configs = [var.waf_log_group_arn]
  redacted_fields {
    single_header { name = "authorization" }
  }
  redacted_fields {
    single_header { name = "cookie" }
  }
  redacted_fields {
    query_string {}
  }
}
