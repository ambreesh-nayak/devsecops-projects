output "alb_dns_name" {
  value = aws_lb.this.dns_name
}

output "app_security_group_id" {
  value = aws_security_group.app.id
}

output "web_acl_arn" {
  value = aws_wafv2_web_acl.alb.arn
}

output "site_url" {
  value = local.use_dns ? "http://${var.domain_name}" : "http://${aws_lb.this.dns_name}"
}
