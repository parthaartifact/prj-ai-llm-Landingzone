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

variable "kms_key_id" {
  type = string
}

variable "gateway_service_name" {
  type = string
}

variable "audit_retention_days" {
  description = "Partition expiry for audit tables. Align with your regulator (e.g. 365+ for BFSI)."
  type        = number
  default     = 400
}

variable "alert_emails" {
  type    = list(string)
  default = []
}

variable "error_rate_threshold" {
  type    = number
  default = 0.5
}

variable "p95_latency_ms" {
  type    = number
  default = 15000
}

variable "guardrail_block_threshold" {
  type    = number
  default = 25
}
