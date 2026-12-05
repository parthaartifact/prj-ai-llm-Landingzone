/**
 * Module: gateway
 *  - Artifact Registry (CMEK, immutable tags, cleanup policy)
 *  - OTel collector config stored in Secret Manager (mounted as a file)
 *  - Cloud Run v2 service:
 *      container 1: LiteLLM proxy (the AI gateway)
 *      container 2: OpenTelemetry collector sidecar -> Cloud Trace / Monitoring
 *    Ingress INTERNAL_ONLY, Direct VPC egress (ALL_TRAFFIC), IAM-authenticated
 *  - run.invoker granted only to approved consumer identities
 */

resource "google_artifact_registry_repository" "images" {
  project       = var.project_id
  location      = var.region
  repository_id = "${var.name_prefix}-images"
  format        = "DOCKER"
  kms_key_name  = var.kms_key_id
  labels        = var.labels

  docker_config {
    immutable_tags = true
  }

  cleanup_policies {
    id     = "keep-last-20"
    action = "KEEP"
    most_recent_versions {
      keep_count = 20
    }
  }
}

# Artifact Registry read for the runtime SA (pull images)
resource "google_artifact_registry_repository_iam_member" "runtime_reader" {
  project    = var.project_id
  location   = google_artifact_registry_repository.images.location
  repository = google_artifact_registry_repository.images.name
  role       = "roles/artifactregistry.reader"
  member     = "serviceAccount:${var.service_account_email}"
}

# ---------------------------------------------------------------------------
# OTel collector config as a secret-backed file
# ---------------------------------------------------------------------------
resource "google_secret_manager_secret" "otel_config" {
  project   = var.project_id
  secret_id = "${var.name_prefix}-otel-config"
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

resource "google_secret_manager_secret_version" "otel_config" {
  secret      = google_secret_manager_secret.otel_config.id
  secret_data = var.otel_collector_config
}

resource "google_secret_manager_secret_iam_member" "otel_config" {
  project   = var.project_id
  secret_id = google_secret_manager_secret.otel_config.secret_id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${var.service_account_email}"
}

# ---------------------------------------------------------------------------
# Cloud Run v2 – LLM gateway
# ---------------------------------------------------------------------------
resource "google_cloud_run_v2_service" "gateway" {
  project             = var.project_id
  name                = "${var.name_prefix}-llm-gateway"
  location            = var.region
  ingress             = var.ingress
  deletion_protection = var.deletion_protection
  labels              = var.labels

  template {
    service_account                  = var.service_account_email
    timeout                          = "300s"
    max_instance_request_concurrency = var.concurrency
    execution_environment            = "EXECUTION_ENVIRONMENT_GEN2"
    labels                           = var.labels

    scaling {
      min_instance_count = var.min_instances
      max_instance_count = var.max_instances
    }

    vpc_access {
      egress = "ALL_TRAFFIC"
      network_interfaces {
        network    = var.network_name
        subnetwork = var.subnet_name
        tags       = [var.network_tag]
      }
    }

    # ---------------- LiteLLM gateway ----------------
    containers {
      name       = "litellm"
      image      = var.gateway_image
      depends_on = ["otel-collector"]

      ports {
        container_port = 4000
      }

      resources {
        limits = {
          cpu    = var.cpu
          memory = var.memory
        }
        cpu_idle          = false
        startup_cpu_boost = true
      }

      dynamic "env" {
        for_each = merge({
          GCP_PROJECT_ID          = var.project_id
          VERTEX_LOCATION         = var.vertex_location
          MODEL_ARMOR_PROJECT     = var.project_id
          MODEL_ARMOR_LOCATION    = var.model_armor_location
          MODEL_ARMOR_TEMPLATE_ID = var.model_armor_template_id
          MODEL_ARMOR_FAIL_OPEN   = "false"
          OTEL_EXPORTER           = "otlp_http"
          OTEL_ENDPOINT           = "http://localhost:4318/v1/traces"
          OTEL_SERVICE_NAME       = "${var.name_prefix}-llm-gateway"
          LITELLM_LOG             = "INFO"
          JSON_LOGS               = "True"
          STORE_MODEL_IN_DB       = "True"
          DEPLOYMENT_ENV          = var.environment
        }, var.extra_env)
        content {
          name  = env.key
          value = env.value
        }
      }

      dynamic "env" {
        for_each = var.secret_env
        content {
          name = env.key
          value_source {
            secret_key_ref {
              secret  = env.value
              version = "latest"
            }
          }
        }
      }

      volume_mounts {
        name       = "redis-ca"
        mount_path = "/secrets/redis-ca"
      }

      startup_probe {
        initial_delay_seconds = 10
        period_seconds        = 10
        failure_threshold     = 18
        timeout_seconds       = 5
        http_get {
          path = "/health/readiness"
          port = 4000
        }
      }

      liveness_probe {
        period_seconds    = 30
        failure_threshold = 3
        timeout_seconds   = 5
        http_get {
          path = "/health/liveliness"
          port = 4000
        }
      }
    }

    # ---------------- OpenTelemetry collector sidecar ----------------
    containers {
      name  = "otel-collector"
      image = var.otel_collector_image
      args  = ["--config=/etc/otelcol/config.yaml"]

      resources {
        limits = {
          cpu    = "0.5"
          memory = "512Mi"
        }
      }

      volume_mounts {
        name       = "otel-config"
        mount_path = "/etc/otelcol"
      }

      startup_probe {
        period_seconds    = 5
        failure_threshold = 12
        http_get {
          path = "/"
          port = 13133
        }
      }
    }

    volumes {
      name = "redis-ca"
      secret {
        secret = var.redis_ca_secret_id
        items {
          version = "latest"
          path    = "ca.pem"
        }
      }
    }

    volumes {
      name = "otel-config"
      secret {
        secret = google_secret_manager_secret.otel_config.secret_id
        items {
          version = "latest"
          path    = "config.yaml"
        }
      }
    }
  }

  traffic {
    type    = "TRAFFIC_TARGET_ALLOCATION_TYPE_LATEST"
    percent = 100
  }

  lifecycle {
    # CI/CD rolls out new images with `gcloud run deploy`; Terraform owns everything else.
    ignore_changes = [
      template[0].containers[0].image,
      client,
      client_version,
    ]
  }

  depends_on = [
    google_secret_manager_secret_iam_member.otel_config,
    google_artifact_registry_repository_iam_member.runtime_reader,
  ]
}

# Only approved consumer identities may invoke the gateway (layer 1 auth).
resource "google_cloud_run_v2_service_iam_member" "invokers" {
  for_each = toset(var.invoker_members)
  project  = var.project_id
  location = google_cloud_run_v2_service.gateway.location
  name     = google_cloud_run_v2_service.gateway.name
  role     = "roles/run.invoker"
  member   = each.value
}
