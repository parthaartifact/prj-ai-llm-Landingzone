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

variable "kms_protection_level" {
  description = "SOFTWARE or HSM. Use HSM for regulated workloads."
  type        = string
  default     = "SOFTWARE"
  validation {
    condition     = contains(["SOFTWARE", "HSM"], var.kms_protection_level)
    error_message = "kms_protection_level must be SOFTWARE or HSM."
  }
}

variable "key_rotation_period" {
  description = "CMEK rotation period (default 90 days)."
  type        = string
  default     = "7776000s"
}

variable "external_provider_secret_names" {
  description = "Secret containers to create for external provider API keys, e.g. [\"openai-api-key\"]."
  type        = list(string)
  default     = []
}
