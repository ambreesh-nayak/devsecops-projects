resource "aws_db_subnet_group" "this" {
  name       = "${var.name}-db-subnets"
  subnet_ids = var.db_subnet_ids
}

resource "aws_security_group" "db" {
  name        = "${var.name}-db-sg"
  description = "Allow MySQL from the app tier only"
  vpc_id      = var.vpc_id

  ingress {
    description     = "MySQL from app"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [var.app_security_group_id]
  }
}

resource "aws_db_instance" "this" {
  #checkov:skip=CKV_AWS_157:Multi-AZ is a variable, off in dev to limit cost
  #checkov:skip=CKV_AWS_293:deletion protection is a variable, on in prod, off in dev and staging
  #checkov:skip=CKV_AWS_118:enhanced monitoring has a cost; not used in dev
  identifier                          = "${var.name}-mysql"
  engine                              = "mysql"
  engine_version                      = "8.0"
  instance_class                      = var.instance_class
  allocated_storage                   = 20
  storage_encrypted                   = true
  db_name                             = var.db_name
  username                            = var.username
  manage_master_user_password         = true # password stored in AWS Secrets Manager
  iam_database_authentication_enabled = true
  auto_minor_version_upgrade          = true
  enabled_cloudwatch_logs_exports     = ["error", "slowquery"]
  copy_tags_to_snapshot               = true
  db_subnet_group_name                = aws_db_subnet_group.this.name
  vpc_security_group_ids              = [aws_security_group.db.id]
  multi_az                            = var.multi_az
  backup_retention_period             = 7
  performance_insights_enabled        = var.performance_insights
  performance_insights_kms_key_id     = var.performance_insights ? aws_kms_key.db[0].arn : null
  skip_final_snapshot                 = !var.deletion_protection
  final_snapshot_identifier           = var.deletion_protection ? "${var.name}-mysql-final" : null
  deletion_protection                 = var.deletion_protection
}

# Customer managed key for Performance Insights data, created only where it is on.
resource "aws_kms_key" "db" {
  count                   = var.performance_insights ? 1 : 0
  description             = "${var.name} RDS Performance Insights"
  enable_key_rotation     = true
  deletion_window_in_days = 30
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "AccountAdministers"
      Effect    = "Allow"
      Principal = { AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root" }
      Action    = "kms:*"
      Resource  = "*"
    }]
  })
}

data "aws_caller_identity" "current" {}
