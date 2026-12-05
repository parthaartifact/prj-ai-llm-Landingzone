output "audit_dataset_id" {
  value = google_bigquery_dataset.audit.dataset_id
}

output "dashboard_id" {
  value = google_monitoring_dashboard.gateway.id
}
