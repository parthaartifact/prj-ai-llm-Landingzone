variable "project_id" {
  type = string
}

variable "name_prefix" {
  type = string
}

variable "enable_vertex_data_access_logs" {
  description = "Enable Data Access audit logs for Vertex AI (recommended for regulated workloads; adds log volume)."
  type        = bool
  default     = true
}
