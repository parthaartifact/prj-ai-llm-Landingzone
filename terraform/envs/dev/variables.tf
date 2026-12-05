variable "project_id" { type = string }
variable "prefix" { type = string }
variable "environment" { type = string }
variable "region" { type = string }
variable "vertex_location" { type = string }
variable "model_armor_location" { type = string }
variable "gateway_image" { type = string }
variable "gateway_subnet_cidr" { type = string }
variable "high_availability" { type = bool }
variable "sql_tier" { type = string }
variable "redis_memory_gb" { type = number }
variable "min_instances" { type = number }
variable "max_instances" { type = number }
variable "kms_protection_level" { type = string }
variable "deletion_protection" { type = bool }

variable "invoker_members" {
  type    = list(string)
  default = []
}

variable "alert_emails" {
  type    = list(string)
  default = []
}

variable "enable_external_providers" {
  type    = bool
  default = false
}

variable "external_provider_cidrs" {
  type    = list(string)
  default = []
}

variable "external_provider_secrets" {
  type    = map(string)
  default = {}
}

variable "enable_vpc_sc" {
  type    = bool
  default = false
}

variable "access_policy_id" {
  type    = string
  default = ""
}

variable "vpc_sc_dry_run" {
  type    = bool
  default = true
}

variable "labels" {
  type    = map(string)
  default = {}
}
