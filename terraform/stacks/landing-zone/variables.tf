variable "project_id" {
  description = "Dedicated GCP project for the LLM landing zone."
  type        = string
}

variable "prefix" {
  description = "Short org/workload prefix, e.g. llmlz."
  type        = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9]{2,9}$", var.prefix))
    error_message = "prefix must be 3-10 lowercase alphanumerics starting with a letter."
  }
}

variable "environment" {
  description = "dev | stg | prod"
  type        = string
  validation {
    condition     = contains(["dev", "stg", "prod"], var.environment)
    error_message = "environment must be dev, stg or prod."
  }
}

variable "region" {
  description = "Primary region – all data stays here (data residency)."
  type        = string
  default     = "asia-south1"
}

variable "vertex_location" {
  description = "Vertex AI location for model calls. Keep equal to region for residency where the model is available."
  type        = string
  default     = "asia-south1"
}

variable "model_armor_location" {
  description = "Model Armor regional endpoint. Verify regional availability in GCP docs."
  type        = string
  default     = "asia-south1"
}

variable "labels" {
  type    = map(string)
  default = {}
}

variable "gateway_subnet_cidr" {
  type    = string
  default = "10.10.0.0/24"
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
  description = "Logical secret name => env var injected into the gateway, e.g. { \"openai-api-key\" = \"OPENAI_API_KEY\" }."
  type        = map(string)
  default     = {}
}

variable "kms_protection_level" {
  type    = string
  default = "SOFTWARE"
}

variable "enable_vertex_data_access_logs" {
  type    = bool
  default = true
}

variable "sql_tier" {
  type    = string
  default = "db-custom-2-7680"
}

variable "high_availability" {
  description = "Regional Cloud SQL + STANDARD_HA Redis."
  type        = bool
  default     = true
}

variable "redis_memory_gb" {
  type    = number
  default = 5
}

variable "prompt_injection_confidence" {
  type    = string
  default = "MEDIUM_AND_ABOVE"
}

variable "gateway_image" {
  description = "Initial gateway image (built by CI and pushed to Artifact Registry)."
  type        = string
}

variable "otel_collector_image" {
  type    = string
  default = "otel/opentelemetry-collector-contrib:0.115.0"
}

variable "min_instances" {
  type    = number
  default = 1
}

variable "max_instances" {
  type    = number
  default = 20
}

variable "invoker_members" {
  description = "Consumer identities allowed to call the gateway."
  type        = list(string)
  default     = []
}

variable "audit_retention_days" {
  type    = number
  default = 400
}

variable "alert_emails" {
  type    = list(string)
  default = []
}

variable "enable_vpc_sc" {
  type    = bool
  default = false
}

variable "access_policy_id" {
  description = "Access Context Manager policy ID (required when enable_vpc_sc = true)."
  type        = string
  default     = ""
}

variable "vpc_sc_dry_run" {
  type    = bool
  default = true
}

variable "deletion_protection" {
  type    = bool
  default = true
}
