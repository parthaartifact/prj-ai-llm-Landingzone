/**
 * Module: observability
 *  - BigQuery audit dataset (CMEK) + log sink of all gateway logs
 *    (request metadata, team/key, model, tokens, cost, guardrail verdicts)
 *  - Log-based metrics: guardrail blocks, budget-exceeded events
 *  - Alert policies: 5xx rate, p95 latency, guardrail spike
 *  - Cloud Monitoring dashboard
 */

resource "google_bigquery_dataset" "audit" {
  project                    = var.project_id
  dataset_id                 = replace("${var.name_prefix}_llm_audit", "-", "_")
  location                   = var.region
  description                = "Immutable audit trail of every LLM request routed through the gateway."
  delete_contents_on_destroy = false
  labels                     = var.labels

  default_table_expiration_ms = var.audit_retention_days * 24 * 60 * 60 * 1000

  default_encryption_configuration {
    kms_key_name = var.kms_key_id
  }
}

resource "google_logging_project_sink" "gateway_audit" {
  project                = var.project_id
  name                   = "${var.name_prefix}-gateway-audit-sink"
  destination            = "bigquery.googleapis.com/projects/${var.project_id}/datasets/${google_bigquery_dataset.audit.dataset_id}"
  unique_writer_identity = true

  filter = <<-EOT
    (resource.type="cloud_run_revision" AND resource.labels.service_name="${var.gateway_service_name}")
    OR (protoPayload.serviceName="aiplatform.googleapis.com")
    OR (resource.type="modelarmor.googleapis.com/SanitizeOperation")
  EOT

  bigquery_options {
    use_partitioned_tables = true
  }
}

resource "google_bigquery_dataset_iam_member" "sink_writer" {
  project    = var.project_id
  dataset_id = google_bigquery_dataset.audit.dataset_id
  role       = "roles/bigquery.dataEditor"
  member     = google_logging_project_sink.gateway_audit.writer_identity
}

# ---------------------------------------------------------------------------
# Log-based metrics
# ---------------------------------------------------------------------------
resource "google_logging_metric" "guardrail_blocks" {
  project = var.project_id
  name    = "${var.name_prefix}/guardrail_blocks"
  filter  = <<-EOT
    resource.type="cloud_run_revision"
    resource.labels.service_name="${var.gateway_service_name}"
    jsonPayload.event="guardrail_blocked"
  EOT

  metric_descriptor {
    metric_kind = "DELTA"
    value_type  = "INT64"
    labels {
      key        = "stage"
      value_type = "STRING"
    }
  }

  label_extractors = {
    "stage" = "EXTRACT(jsonPayload.stage)"
  }
}

resource "google_logging_metric" "budget_exceeded" {
  project = var.project_id
  name    = "${var.name_prefix}/budget_exceeded"
  filter  = <<-EOT
    resource.type="cloud_run_revision"
    resource.labels.service_name="${var.gateway_service_name}"
    (textPayload:"Budget has been exceeded" OR jsonPayload.message:"Budget has been exceeded")
  EOT

  metric_descriptor {
    metric_kind = "DELTA"
    value_type  = "INT64"
  }
}

# ---------------------------------------------------------------------------
# Alerting
# ---------------------------------------------------------------------------
resource "google_monitoring_notification_channel" "email" {
  for_each     = toset(var.alert_emails)
  project      = var.project_id
  display_name = "LLM Gateway alerts - ${each.value}"
  type         = "email"
  labels = {
    email_address = each.value
  }
}

locals {
  channels = [for c in google_monitoring_notification_channel.email : c.id]
}

resource "google_monitoring_alert_policy" "error_rate" {
  project      = var.project_id
  display_name = "[${var.name_prefix}] LLM gateway 5xx rate high"
  combiner     = "OR"

  conditions {
    display_name = "5xx responses > ${var.error_rate_threshold}/s"
    condition_threshold {
      filter          = "resource.type=\"cloud_run_revision\" AND resource.labels.service_name=\"${var.gateway_service_name}\" AND metric.type=\"run.googleapis.com/request_count\" AND metric.labels.response_code_class=\"5xx\""
      comparison      = "COMPARISON_GT"
      threshold_value = var.error_rate_threshold
      duration        = "300s"
      aggregations {
        alignment_period   = "60s"
        per_series_aligner = "ALIGN_RATE"
      }
    }
  }

  notification_channels = local.channels
  documentation {
    content   = "See docs/runbook.md#gateway-5xx for triage steps."
    mime_type = "text/markdown"
  }
}

resource "google_monitoring_alert_policy" "latency" {
  project      = var.project_id
  display_name = "[${var.name_prefix}] LLM gateway p95 latency high"
  combiner     = "OR"

  conditions {
    display_name = "p95 latency > ${var.p95_latency_ms} ms"
    condition_threshold {
      filter          = "resource.type=\"cloud_run_revision\" AND resource.labels.service_name=\"${var.gateway_service_name}\" AND metric.type=\"run.googleapis.com/request_latencies\""
      comparison      = "COMPARISON_GT"
      threshold_value = var.p95_latency_ms
      duration        = "600s"
      aggregations {
        alignment_period     = "60s"
        per_series_aligner   = "ALIGN_PERCENTILE_95"
        cross_series_reducer = "REDUCE_MAX"
      }
    }
  }

  notification_channels = local.channels
  documentation {
    content   = "See docs/runbook.md#high-latency."
    mime_type = "text/markdown"
  }
}

resource "google_monitoring_alert_policy" "guardrail_spike" {
  project      = var.project_id
  display_name = "[${var.name_prefix}] Guardrail block spike (possible attack)"
  combiner     = "OR"

  conditions {
    display_name = "Guardrail blocks > ${var.guardrail_block_threshold} in 5 min"
    condition_threshold {
      filter          = "resource.type=\"cloud_run_revision\" AND metric.type=\"logging.googleapis.com/user/${google_logging_metric.guardrail_blocks.name}\""
      comparison      = "COMPARISON_GT"
      threshold_value = var.guardrail_block_threshold
      duration        = "0s"
      aggregations {
        alignment_period     = "300s"
        per_series_aligner   = "ALIGN_SUM"
        cross_series_reducer = "REDUCE_SUM"
      }
    }
  }

  notification_channels = local.channels
  documentation {
    content   = "See docs/runbook.md#guardrail-spike. Identify the key/team in the BigQuery audit dataset."
    mime_type = "text/markdown"
  }
}

resource "google_monitoring_dashboard" "gateway" {
  project = var.project_id
  dashboard_json = templatefile("${path.module}/dashboard.json.tftpl", {
    title        = "LLM Gateway – ${var.name_prefix}"
    service_name = var.gateway_service_name
    block_metric = google_logging_metric.guardrail_blocks.name
  })
}
