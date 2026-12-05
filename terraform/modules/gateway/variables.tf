variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "environment" {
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

variable "service_account_email" {
  type = string
}

variable "network_name" {
  type = string
}

variable "subnet_name" {
  type = string
}

variable "network_tag" {
  type = string
}

variable "ingress" {
  description = "INGRESS_TRAFFIC_INTERNAL_ONLY (default) or INGRESS_TRAFFIC_INTERNAL_LOAD_BALANCER."
  type        = string
  default     = "INGRESS_TRAFFIC_INTERNAL_ONLY"
  validation {
    condition     = contains(["INGRESS_TRAFFIC_INTERNAL_ONLY", "INGRESS_TRAFFIC_INTERNAL_LOAD_BALANCER"], var.ingress)
    error_message = "Public ingress is not allowed for the LLM gateway."
  }
}

variable "gateway_image" {
  description = "Initial image. Later rollouts are done by CI (gcloud run deploy)."
  type        = string
}

variable "otel_collector_image" {
  description = "OpenTelemetry collector (contrib) image – mirror into Artifact Registry for prod."
  type        = string
  default     = "otel/opentelemetry-collector-contrib:0.115.0"
}

variable "cpu" {
  type    = string
  default = "2"
}

variable "memory" {
  type    = string
  default = "4Gi"
}

variable "concurrency" {
  type    = number
  default = 80
}

variable "min_instances" {
  type    = number
  default = 1
}

variable "max_instances" {
  type    = number
  default = 20
}

variable "vertex_location" {
  type = string
}

variable "model_armor_location" {
  type = string
}

variable "model_armor_template_id" {
  type = string
}

variable "secret_env" {
  description = "ENV_VAR_NAME => Secret Manager secret_id (latest version)."
  type        = map(string)
}

variable "redis_ca_secret_id" {
  type = string
}

variable "extra_env" {
  description = "Additional plain-text env vars."
  type        = map(string)
  default     = {}
}

variable "invoker_members" {
  description = "IAM members allowed to call the gateway, e.g. serviceAccount:app-a@proj.iam.gserviceaccount.com"
  type        = list(string)
  default     = []
}

variable "deletion_protection" {
  type    = bool
  default = true
}

variable "otel_collector_config" {
  description = "Rendered OpenTelemetry collector YAML (see gateway/otel/collector-config.yaml)."
  type        = string
}
