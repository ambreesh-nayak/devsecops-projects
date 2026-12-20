variable "name" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "db_subnet_ids" {
  type = list(string)
}

variable "app_security_group_id" {
  type = string
}

variable "instance_class" {
  type    = string
  default = "db.t3.micro"
}

variable "db_name" {
  type    = string
  default = "appdb"
}

variable "username" {
  type    = string
  default = "appadmin"
}

variable "multi_az" {
  type    = bool
  default = false
}

variable "deletion_protection" {
  description = "Refuse deletes and keep a final snapshot. On in prod."
  type        = bool
  default     = false
}

variable "performance_insights" {
  description = "RDS Performance Insights (not available on db.t3.micro)"
  type        = bool
  default     = false
}
