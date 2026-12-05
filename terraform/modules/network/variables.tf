variable "project_id" {
  description = "GCP project ID hosting the landing zone."
  type        = string
}

variable "region" {
  description = "Primary region (data residency boundary)."
  type        = string
}

variable "name_prefix" {
  description = "Prefix applied to every resource name, e.g. llmlz-prod."
  type        = string
}

variable "gateway_subnet_cidr" {
  description = "CIDR for the gateway subnet used by Cloud Run Direct VPC egress (/26 or larger recommended)."
  type        = string
  default     = "10.10.0.0/24"
}

variable "psa_prefix_length" {
  description = "Prefix length of the Private Service Access range for Cloud SQL / Memorystore."
  type        = number
  default     = 20
}

variable "use_restricted_vip" {
  description = "Use restricted.googleapis.com (required with VPC Service Controls)."
  type        = bool
  default     = true
}

variable "enable_external_providers" {
  description = "Allow egress via Cloud NAT to external LLM providers (OpenAI, Anthropic API, ...)."
  type        = bool
  default     = false
}

variable "external_provider_cidrs" {
  description = "Destination CIDRs allowed for external providers. Keep as narrow as possible."
  type        = list(string)
  default     = []
}
