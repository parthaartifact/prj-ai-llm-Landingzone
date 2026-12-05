output "sql_instance_name" {
  value = google_sql_database_instance.postgres.name
}

output "sql_connection_name" {
  value = google_sql_database_instance.postgres.connection_name
}

output "redis_host" {
  value = google_redis_instance.cache.host
}

output "database_url_secret_id" {
  value = google_secret_manager_secret.conn["database-url"].secret_id
}

output "redis_url_secret_id" {
  value = google_secret_manager_secret.conn["redis-url"].secret_id
}

output "redis_ca_secret_id" {
  value = google_secret_manager_secret.conn["redis-ca"].secret_id
}
