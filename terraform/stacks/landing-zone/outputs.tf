output "gateway_url" {
  description = "Internal URL that consumer apps use as OpenAI base_url (append /v1)."
  value       = module.gateway.service_uri
}

output "gateway_service_account" {
  value = module.iam.gateway_sa_email
}

output "artifact_registry_repo" {
  value = module.gateway.artifact_registry_repo
}

output "master_key_secret_id" {
  description = "Admin key secret (platform team only). Used to create teams/virtual keys."
  value       = module.security.master_key_secret_id
}

output "audit_dataset_id" {
  value = module.observability.audit_dataset_id
}

output "model_armor_template_id" {
  value = module.model_armor.template_id
}

output "network_name" {
  value = module.network.network_name
}
