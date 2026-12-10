variable "aws_region" {
  type    = string
  default = "ap-south-1"
}

variable "instance_type" {
  type    = string
  default = "t3.small"
}

variable "root_volume_gb" {
  type    = number
  default = 20
}

variable "app_port" {
  description = "Port the frontend container publishes on the host"
  type        = number
  default     = 8080
}

variable "allowed_cidr" {
  description = "Who may reach the app, e.g. 203.0.113.7/32 (your IP). Use 0.0.0.0/0 only for a public demo."
  type        = string
}

variable "github_repo" {
  type    = string
  default = "Sunloid/DevSecOps_Automated_CICD_pipeline"
}

variable "github_environment" {
  description = "GitHub Actions environment allowed to assume the deploy role"
  type        = string
  default     = "production"
}

variable "create_github_oidc_provider" {
  description = "Set to false if your AWS account already has the GitHub OIDC provider"
  type        = bool
  default     = true
}