# Optional Route 53 name for the site: an alias record that points at the load balancer,
# and a health check that probes the site through that name every 30 seconds.
# Leave domain_name empty to skip both (the lab then uses the load balancer's own DNS name).

locals {
  use_dns = var.domain_name != "" && var.route53_zone_id != ""
}

resource "aws_route53_record" "site" {
  count   = local.use_dns ? 1 : 0
  zone_id = var.route53_zone_id
  name    = var.domain_name
  type    = "A"

  alias {
    name                   = aws_lb.this.dns_name
    zone_id                = aws_lb.this.zone_id
    evaluate_target_health = true
  }
}

resource "aws_route53_health_check" "site" {
  count             = local.use_dns ? 1 : 0
  fqdn              = var.domain_name
  type              = "HTTP"
  port              = 80
  resource_path     = "/"
  request_interval  = 30
  failure_threshold = 3

  tags = {
    Name = "${var.name}-site"
  }
}
