/**
 * Module: model-armor
 * Central Model Armor template applied by the gateway to EVERY prompt and
 * response, regardless of which application or model is used:
 *  - Prompt-injection & jailbreak detection
 *  - Sensitive Data Protection (PII / secrets)
 *  - Responsible-AI filters (hate, harassment, sexual, dangerous)
 *  - Malicious URL detection
 */

resource "google_model_armor_template" "this" {
  project     = var.project_id
  location    = var.location
  template_id = var.template_id

  filter_config {
    rai_settings {
      dynamic "rai_filters" {
        for_each = var.rai_filters
        content {
          filter_type      = rai_filters.key
          confidence_level = rai_filters.value
        }
      }
    }

    sdp_settings {
      basic_config {
        filter_enforcement = "ENABLED"
      }
    }

    pi_and_jailbreak_filter_settings {
      filter_enforcement = "ENABLED"
      confidence_level   = var.prompt_injection_confidence
    }

    malicious_uri_filter_settings {
      filter_enforcement = "ENABLED"
    }
  }

  template_metadata {
    log_template_operations = true
    log_sanitize_operations = true
  }
}
