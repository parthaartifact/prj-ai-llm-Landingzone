output "gateway_sa_email" {
  value = google_service_account.gateway.email
}

output "gateway_sa_member" {
  value = "serviceAccount:${google_service_account.gateway.email}"
}
