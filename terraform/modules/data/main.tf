/**
 * Module: data
 *  - Cloud SQL for PostgreSQL (private IP only, CMEK, TLS enforced, PITR)
 *    Stores virtual keys, teams, budgets, spend logs, model catalogue.
 *  - Memorystore for Redis (private, AUTH + in-transit TLS)
 *    Response cache, rate-limit / TPM-RPM counters across instances.
 *  - Connection strings written to Secret Manager (CMEK, regional).
 */

# ---------------------------------------------------------------------------
# Cloud SQL – PostgreSQL
# ---------------------------------------------------------------------------
resource "random_password" "db" {
  length  = 32
  special = false
}

resource "random_id" "sql_suffix" {
  byte_length = 2
}

resource "google_sql_database_instance" "postgres" {
  project             = var.project_id
  name                = "${var.name_prefix}-pg-${random_id.sql_suffix.hex}"
  region              = var.region
  database_version    = var.postgres_version
  encryption_key_name = var.kms_key_id
  deletion_protection = var.deletion_protection

  settings {
    tier                        = var.sql_tier
    edition                     = "ENTERPRISE"
    availability_type           = var.sql_high_availability ? "REGIONAL" : "ZONAL"
    disk_type                   = "PD_SSD"
    disk_autoresize             = true
    deletion_protection_enabled = var.deletion_protection
    user_labels                 = var.labels

    ip_configuration {
      ipv4_enabled                                  = false
      private_network                               = var.network_id
      ssl_mode                                      = "ENCRYPTED_ONLY"
      enable_private_path_for_google_cloud_services = true
    }

    backup_configuration {
      enabled                        = true
      point_in_time_recovery_enabled = true
      start_time                     = "20:30" # UTC
      transaction_log_retention_days = 7
      backup_retention_settings {
        retained_backups = 14
      }
    }

    maintenance_window {
      day          = 7
      hour         = 21
      update_track = "stable"
    }

    insights_config {
      query_insights_enabled  = true
      record_application_tags = true
      record_client_address   = false
    }

    database_flags {
      name  = "log_connections"
      value = "on"
    }
    database_flags {
      name  = "log_disconnections"
      value = "on"
    }
    database_flags {
      name  = "log_min_duration_statement"
      value = "1000"
    }
  }

  depends_on = [var.psa_connection_id]
}

resource "google_sql_database" "litellm" {
  project  = var.project_id
  name     = "litellm"
  instance = google_sql_database_instance.postgres.name
}

resource "google_sql_user" "litellm" {
  project  = var.project_id
  name     = "litellm"
  instance = google_sql_database_instance.postgres.name
  password = random_password.db.result
}

# ---------------------------------------------------------------------------
# Memorystore for Redis
# ---------------------------------------------------------------------------
resource "google_redis_instance" "cache" {
  project                 = var.project_id
  name                    = "${var.name_prefix}-redis"
  region                  = var.region
  tier                    = var.redis_tier
  memory_size_gb          = var.redis_memory_gb
  redis_version           = "REDIS_7_2"
  authorized_network      = var.network_id
  connect_mode            = "PRIVATE_SERVICE_ACCESS"
  auth_enabled            = true
  transit_encryption_mode = "SERVER_AUTHENTICATION"
  customer_managed_key    = var.redis_cmek_enabled ? var.kms_key_id : null
  labels                  = var.labels

  maintenance_policy {
    weekly_maintenance_window {
      day = "SUNDAY"
      start_time {
        hours   = 21
        minutes = 0
      }
    }
  }

  depends_on = [var.psa_connection_id]
}

# ---------------------------------------------------------------------------
# Connection secrets (consumed by Cloud Run as env vars / files)
# ---------------------------------------------------------------------------
locals {
  database_url = format(
    "postgresql://%s:%s@%s:5432/%s?sslmode=require",
    google_sql_user.litellm.name,
    random_password.db.result,
    google_sql_database_instance.postgres.private_ip_address,
    google_sql_database.litellm.name,
  )

  # TLS port 6378 when transit encryption is enabled; CA mounted as a file.
  redis_url = format(
    "rediss://:%s@%s:%d/0?ssl_ca_certs=/secrets/redis-ca/ca.pem",
    google_redis_instance.cache.auth_string,
    google_redis_instance.cache.host,
    google_redis_instance.cache.port,
  )

  connection_secrets = {
    "database-url" = local.database_url
    "redis-url"    = local.redis_url
    "redis-ca"     = google_redis_instance.cache.server_ca_certs[0].cert
  }
}

resource "google_secret_manager_secret" "conn" {
  for_each  = toset(keys(local.connection_secrets))
  project   = var.project_id
  secret_id = "${var.name_prefix}-${each.value}"
  labels    = var.labels

  replication {
    user_managed {
      replicas {
        location = var.region
        customer_managed_encryption {
          kms_key_name = var.kms_key_id
        }
      }
    }
  }
}

resource "google_secret_manager_secret_version" "conn" {
  for_each    = toset(keys(local.connection_secrets))
  secret      = google_secret_manager_secret.conn[each.value].id
  secret_data = local.connection_secrets[each.value]
}
