terraform {
  required_version = ">= 1.6"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
  # Remote state with locking: terraform init -backend-config=backend.hcl
  # (CI validates with -backend=false and never touches state.)
  backend "s3" {}
}

provider "aws" {
  region = var.region
  default_tags {
    tags = {
      Project     = "3tier"
      Environment = "prod"
      ManagedBy   = "terraform"
    }
  }
}

variable "region" {
  type    = string
  default = "ap-south-1"
}

variable "domain_name" {
  description = "Optional site name in Route 53, such as shop.example.com"
  type        = string
  default     = ""
}

variable "route53_zone_id" {
  description = "Hosted zone for domain_name"
  type        = string
  default     = ""
}

module "network" {
  source = "../../modules/network"
  name   = "prod-3tier"
  cidr   = "10.40.0.0/16"
}

module "web" {
  source            = "../../modules/web"
  name              = "prod-3tier"
  vpc_id            = module.network.vpc_id
  public_subnet_ids = module.network.public_subnet_ids
  app_subnet_ids    = module.network.app_subnet_ids
  vpc_cidr          = module.network.vpc_cidr_block
  instance_type     = "t3.medium"
  min_size          = 3
  max_size          = 9
  domain_name       = var.domain_name
  route53_zone_id   = var.route53_zone_id
}

module "database" {
  source                = "../../modules/database"
  name                  = "prod-3tier"
  vpc_id                = module.network.vpc_id
  db_subnet_ids         = module.network.db_subnet_ids
  app_security_group_id = module.web.app_security_group_id
  instance_class        = "db.t3.medium"
  multi_az              = true
  deletion_protection   = true
  performance_insights  = true
}

output "website_url" {
  value = module.web.site_url
}

output "db_endpoint" {
  value = module.database.endpoint
}
