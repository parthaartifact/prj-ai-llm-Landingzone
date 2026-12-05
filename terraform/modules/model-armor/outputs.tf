output "template_name" {
  description = "Full resource name: projects/<p>/locations/<l>/templates/<id>"
  value       = google_model_armor_template.this.name
}

output "template_id" {
  value = google_model_armor_template.this.template_id
}
