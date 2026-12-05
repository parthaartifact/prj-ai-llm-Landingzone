/**
 * Module: security
 *  - Regional Cloud KMS key ring + CMEK key (auto-rotation)
 *  - Grants CMEK usage to Google service agents (Cloud SQL, Secret Manager,
 *    Artifact Registry, BigQuery)
 *  - Gateway secrets (master key, salt key) stored in Secret Manager with CMEK
 *    and pinned to the region (data residency)
 */

data "google_project" "this" {
  project_id = var.project_id
}

data "google_bigquery_default_service_account" "bq" {
  project = var.project_id
}

resource "google_kms_key_ring" "this" {
  project  = var.project_id
  name     = "${var.name_prefix}-keyring"
  location = var.region
}

resource "google_kms_crypto_key" "cmek" {
  name            = "${var.name_prefix}-cmek"
  key_ring        = google_kms_key_ring.this.id
  rotation_period = var.key_rotation_period
  purpose         = "ENCRYPT_DECRYPT"

  version_template {
    algorithm        = "GOOGLE_SYMMETRIC_ENCRYPTION"
    protection_level = var.kms_protection_level
  }

  lifecycle {
    prevent_destroy = true
  }
}

# Service agents must exist before they can be granted on the key.
resource "google_project_service_identity" "agents" {
  provider = google-beta
  for_each = toset([
    "sqladmin.googleapis.com",
    "secretmanager.googleapis.com",
    "artifactregistry.googleapis.com",
  ])
  project = var.project_id
  service = each.value
}

resource "google_kms_crypto_key_iam_member" "service_agents" {
  for_each = merge(
    { for k, v in google_project_service_identity.agents : k => v.member },
    { "bigquery.googleapis.com" = "serviceAccount:${data.google_bigquery_default_service_account.bq.email}" },
  )
  crypto_key_id = google_kms_crypto_key.cmek.id
  role          = "roles/cloudkms.cryptoKeyEncrypterDecrypter"
  member        = each.value
}

# ---------------------------------------------------------------------------
# Gateway secrets
# ---------------------------------------------------------------------------
resource "random_password" "master_key" {
  length  = 48
  special = false
}

resource "random_password" "salt_key" {
  length  = 48
  special = false
}

locals {
  generated_secrets = {
    "litellm-master-key" = "sk-${random_password.master_key.result}"
    "litellm-salt-key"   = random_password.salt_key.result
  }
}

resource "google_secret_manager_secret" "generated" {
  for_each  = local.generated_secrets
  project   = var.project_id
  secret_id = "${var.name_prefix}-${each.key}"
  labels    = var.labels

  replication {
    user_managed {
      replicas {
        location = var.region
        customer_managed_encryption {
          kms_key_name = google_kms_crypto_key.cmek.id
        }
      }
    }
  }

  depends_on = [google_kms_crypto_key_iam_member.service_agents]
}

resource "google_secret_manager_secret_version" "generated" {
  for_each    = local.generated_secrets
  secret      = google_secret_manager_secret.generated[each.key].id
  secret_data = each.value
}

# Empty containers for optional external provider keys. Values are added
# out-of-band (gcloud secrets versions add ...) and NEVER committed to Git.
resource "google_secret_manager_secret" "provider_keys" {
  for_each  = toset(var.external_provider_secret_names)
  project   = var.project_id
  secret_id = "${var.name_prefix}-${each.value}"
  labels    = var.labels

  replication {
    user_managed {
      replicas {
        location = var.region
        customer_managed_encryption {
          kms_key_name = google_kms_crypto_key.cmek.id
        }
      }
    }
  }

  depends_on = [google_kms_crypto_key_iam_member.service_agents]
}
