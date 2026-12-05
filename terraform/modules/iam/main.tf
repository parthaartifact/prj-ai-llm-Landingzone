/**
 * Module: iam
 * Dedicated, least-privilege runtime identity for the gateway.
 * No service account keys are ever created – Cloud Run uses the attached SA.
 * Secret-level access is granted per secret in the stack (not project-wide).
 */

resource "google_service_account" "gateway" {
  project      = var.project_id
  account_id   = "${var.name_prefix}-gw-sa"
  display_name = "LLM Gateway runtime (${var.name_prefix})"
  description  = "Runtime identity for the LiteLLM gateway on Cloud Run. No keys."
}

locals {
  gateway_project_roles = [
    "roles/aiplatform.user",        # call Vertex AI models (Gemini, Claude/Llama via Model Garden)
    "roles/modelarmor.user",        # sanitize prompts / responses
    "roles/cloudsql.client",        # connect to Cloud SQL
    "roles/logging.logWriter",      # structured logs
    "roles/monitoring.metricWriter",# custom metrics
    "roles/cloudtrace.agent",       # OpenTelemetry traces
  ]
}

resource "google_project_iam_member" "gateway" {
  for_each = toset(local.gateway_project_roles)
  project  = var.project_id
  role     = each.value
  member   = "serviceAccount:${google_service_account.gateway.email}"
}

# Data Access audit logs for Vertex AI – who called which model, when.
resource "google_project_iam_audit_config" "aiplatform" {
  count   = var.enable_vertex_data_access_logs ? 1 : 0
  project = var.project_id
  service = "aiplatform.googleapis.com"

  audit_log_config {
    log_type = "ADMIN_READ"
  }
  audit_log_config {
    log_type = "DATA_READ"
  }
  audit_log_config {
    log_type = "DATA_WRITE"
  }
}
