output "gateway_url" {
  value = module.landing_zone.gateway_url
}

output "gateway_service_account" {
  value = module.landing_zone.gateway_service_account
}

output "artifact_registry_repo" {
  value = module.landing_zone.artifact_registry_repo
}

output "master_key_secret_id" {
  value = module.landing_zone.master_key_secret_id
}

output "audit_dataset_id" {
  value = module.landing_zone.audit_dataset_id
}
