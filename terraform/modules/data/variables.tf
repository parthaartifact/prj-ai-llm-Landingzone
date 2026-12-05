variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "name_prefix" {
  type = string
}

variable "labels" {
  type    = map(string)
  default = {}
}

variable "network_id" {
  description = "Self-link / ID of the VPC with Private Service Access."
  type        = string
}

variable "psa_connection_id" {
  description = "PSA connection ID (ensures peering exists before instances)."
  type        = string
}

variable "kms_key_id" {
  description = "CMEK key used for Cloud SQL, Redis (optional) and secrets."
  type        = string
}

variable "postgres_version" {
  type    = string
  default = "POSTGRES_16"
}

variable "sql_tier" {
  description = "Cloud SQL machine tier, e.g. db-custom-2-7680."
  type        = string
  default     = "db-custom-2-7680"
}

variable "sql_high_availability" {
  description = "REGIONAL (HA) when true. Always true for prod."
  type        = bool
  default     = true
}

variable "redis_tier" {
  description = "BASIC or STANDARD_HA."
  type        = string
  default     = "STANDARD_HA"
}

variable "redis_memory_gb" {
  type    = number
  default = 5
}

variable "redis_cmek_enabled" {
  description = "Encrypt Redis with CMEK (requires KMS grant to the Redis service agent)."
  type        = bool
  default     = false
}

variable "deletion_protection" {
  type    = bool
  default = true
}
