output "network_id" {
  value = google_compute_network.vpc.id
}

output "network_name" {
  value = google_compute_network.vpc.name
}

output "subnet_id" {
  value = google_compute_subnetwork.gateway.id
}

output "subnet_name" {
  value = google_compute_subnetwork.gateway.name
}

output "gateway_network_tag" {
  value = local.gateway_network_tag
}

output "psa_connection_id" {
  description = "Use in depends_on for Cloud SQL / Memorystore."
  value       = google_service_networking_connection.psa.id
}
