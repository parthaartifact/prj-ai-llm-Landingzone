output "state_bucket" {
  value = google_storage_bucket.tfstate.name
}

output "cicd_service_account" {
  description = "Set as GitHub secret GCP_CICD_SA."
  value       = google_service_account.cicd.email
}

output "workload_identity_provider" {
  description = "Set as GitHub secret GCP_WIF_PROVIDER."
  value       = google_iam_workload_identity_pool_provider.github.name
}
