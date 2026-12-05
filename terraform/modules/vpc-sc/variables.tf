variable "access_policy_id" {
  type = string
}

variable "project_number" {
  type = string
}

variable "name_prefix" {
  type = string
}

variable "dry_run" {
  description = "true = log violations only (recommended first). false = enforce."
  type        = bool
  default     = true
}

variable "restricted_services" {
  type = list(string)
  default = [
    "aiplatform.googleapis.com",
    "modelarmor.googleapis.com",
    "secretmanager.googleapis.com",
    "bigquery.googleapis.com",
    "sqladmin.googleapis.com",
    "cloudkms.googleapis.com",
    "storage.googleapis.com",
    "logging.googleapis.com",
    "artifactregistry.googleapis.com",
    "run.googleapis.com",
    "redis.googleapis.com",
  ]
}
