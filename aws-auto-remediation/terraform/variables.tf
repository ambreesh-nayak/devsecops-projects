variable "region" {
  type    = string
  default = "ap-south-1"
}

variable "name" {
  type    = string
  default = "auto-remediation"
}

variable "dry_run" {
  description = "Report only. Start with true, read the alerts, then set false to let it fix things."
  type        = bool
  default     = true
}

variable "alert_email" {
  description = "Address that receives the alerts. Leave empty to skip the email subscription."
  type        = string
  default     = ""
}

variable "guardduty_min_severity" {
  description = "Lowest GuardDuty severity (1-10) that reaches the function. 7 is High."
  type        = number
  default     = 7
}
