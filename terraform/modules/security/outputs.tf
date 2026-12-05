output "kms_key_id" {
  description = "CMEK key ID. Depends on service-agent grants so consumers never race the IAM binding."
  value       = google_kms_crypto_key.cmek.id
  depends_on  = [google_kms_crypto_key_iam_member.service_agents]
}

output "project_number" {
  value = data.google_project.this.number
}

output "master_key_secret_id" {
  value = google_secret_manager_secret.generated["litellm-master-key"].secret_id
}

output "salt_key_secret_id" {
  value = google_secret_manager_secret.generated["litellm-salt-key"].secret_id
}

output "provider_key_secret_ids" {
  description = "Map of logical name => Secret Manager secret_id."
  value       = { for k, v in google_secret_manager_secret.provider_keys : k => v.secret_id }
}
