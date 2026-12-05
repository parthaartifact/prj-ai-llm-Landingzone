output "service_name" {
  value = google_cloud_run_v2_service.gateway.name
}

output "service_uri" {
  description = "Internal gateway URL (reachable only from inside the VPC / perimeter)."
  value       = google_cloud_run_v2_service.gateway.uri
}

output "artifact_registry_repo" {
  value = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.images.repository_id}"
}
