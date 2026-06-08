variable "aws_region" {
  type        = string
  default     = "ap-south-1"
  description = "AWS deployment region (Mumbai by default for RBI localized compliance)"
}

variable "environment" {
  type        = string
  default     = "production"
  description = "Target environment for IaC configuration"
}

variable "db_password" {
  type        = string
  sensitive   = true
  description = "Database administrator password"
}

variable "redis_auth_token" {
  type        = string
  sensitive   = true
  description = "Redis cluster auth token"
}

variable "rabbitmq_password" {
  type        = string
  sensitive   = true
  description = "RabbitMQ broker administrator password"
}
