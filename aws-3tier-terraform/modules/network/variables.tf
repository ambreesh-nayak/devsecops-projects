variable "name" {
  description = "Prefix for resource names"
  type        = string
}

variable "cidr" {
  description = "VPC CIDR block"
  type        = string
}

variable "az_count" {
  description = "Number of availability zones to use"
  type        = number
  default     = 2
}
