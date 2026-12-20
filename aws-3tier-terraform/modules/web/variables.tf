variable "name" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "vpc_cidr" {
  description = "VPC CIDR block, used to limit outbound rules"
  type        = string
}

variable "public_subnet_ids" {
  type = list(string)
}

variable "app_subnet_ids" {
  type = list(string)
}

variable "instance_type" {
  type    = string
  default = "t3.micro"
}

variable "min_size" {
  type    = number
  default = 2
}

variable "max_size" {
  type    = number
  default = 4
}

variable "waf_rate_limit" {
  description = "Requests per 5 minutes from one IP address before WAF blocks it"
  type        = number
  default     = 1000
}

variable "domain_name" {
  description = "Name for the site, such as shop.example.com. Empty skips Route 53."
  type        = string
  default     = ""
}

variable "route53_zone_id" {
  description = "Hosted zone that holds domain_name. Empty skips Route 53."
  type        = string
  default     = ""
}
