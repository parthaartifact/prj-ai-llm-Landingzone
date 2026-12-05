/**
 * Module: vpc-sc (optional, org-level)
 * Service perimeter around the landing-zone project so Vertex AI, Model Armor,
 * Secret Manager, BigQuery, Cloud SQL, KMS and Storage cannot be called from
 * outside the perimeter, and data cannot be exfiltrated to other projects.
 *
 * Requires an existing Access Context Manager policy and
 * roles/accesscontextmanager.policyAdmin at org level.
 * Start with dry-run mode (use_explicit_dry_run_spec) before enforcing.
 */

resource "google_access_context_manager_service_perimeter" "this" {
  parent         = "accessPolicies/${var.access_policy_id}"
  name           = "accessPolicies/${var.access_policy_id}/servicePerimeters/${replace(var.name_prefix, "-", "_")}_llm_lz"
  title          = "${var.name_prefix}-llm-landing-zone"
  perimeter_type = "PERIMETER_TYPE_REGULAR"

  use_explicit_dry_run_spec = var.dry_run

  dynamic "spec" {
    for_each = var.dry_run ? [1] : []
    content {
      resources           = ["projects/${var.project_number}"]
      restricted_services = var.restricted_services
      vpc_accessible_services {
        enable_restriction = true
        allowed_services   = var.restricted_services
      }
    }
  }

  dynamic "status" {
    for_each = var.dry_run ? [] : [1]
    content {
      resources           = ["projects/${var.project_number}"]
      restricted_services = var.restricted_services
      vpc_accessible_services {
        enable_restriction = true
        allowed_services   = var.restricted_services
      }
    }
  }
}
