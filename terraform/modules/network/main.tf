/**
 * Module: network
 * Private VPC for the LLM gateway:
 *  - Dedicated subnet with Private Google Access + flow logs
 *  - Private Service Access (PSA) peering for Cloud SQL and Memorystore
 *  - Private DNS so *.googleapis.com resolves to the private/restricted VIP
 *  - Default-deny egress firewall with explicit allow rules
 *  - Optional Cloud NAT for approved external LLM providers
 */

locals {
  # restricted.googleapis.com is required when VPC Service Controls is enforced
  google_api_vip_name  = var.use_restricted_vip ? "restricted.googleapis.com." : "private.googleapis.com."
  google_api_vip_cidr  = var.use_restricted_vip ? "199.36.153.4/30" : "199.36.153.8/30"
  google_api_vip_ips   = var.use_restricted_vip ? ["199.36.153.4", "199.36.153.5", "199.36.153.6", "199.36.153.7"] : ["199.36.153.8", "199.36.153.9", "199.36.153.10", "199.36.153.11"]
  gateway_network_tag  = "llm-gateway"
}

resource "google_compute_network" "vpc" {
  project                         = var.project_id
  name                            = "${var.name_prefix}-vpc"
  auto_create_subnetworks         = false
  routing_mode                    = "REGIONAL"
  delete_default_routes_on_create = false
}

resource "google_compute_subnetwork" "gateway" {
  project                  = var.project_id
  name                     = "${var.name_prefix}-gateway-snet"
  region                   = var.region
  network                  = google_compute_network.vpc.id
  ip_cidr_range            = var.gateway_subnet_cidr
  private_ip_google_access = true

  log_config {
    aggregation_interval = "INTERVAL_5_SEC"
    flow_sampling        = 0.5
    metadata             = "INCLUDE_ALL_METADATA"
  }
}

# ---------------------------------------------------------------------------
# Private Service Access (Cloud SQL + Memorystore private IPs)
# ---------------------------------------------------------------------------
resource "google_compute_global_address" "psa" {
  project       = var.project_id
  name          = "${var.name_prefix}-psa-range"
  purpose       = "VPC_PEERING"
  address_type  = "INTERNAL"
  prefix_length = var.psa_prefix_length
  network       = google_compute_network.vpc.id
}

resource "google_service_networking_connection" "psa" {
  network                 = google_compute_network.vpc.id
  service                 = "servicenetworking.googleapis.com"
  reserved_peering_ranges = [google_compute_global_address.psa.name]
}

# ---------------------------------------------------------------------------
# Private DNS for Google APIs (Vertex AI, Model Armor, Secret Manager, ...)
# ---------------------------------------------------------------------------
resource "google_dns_managed_zone" "googleapis" {
  project     = var.project_id
  name        = "${var.name_prefix}-googleapis"
  dns_name    = "googleapis.com."
  description = "Routes Google API traffic to the ${local.google_api_vip_name} VIP"
  visibility  = "private"

  private_visibility_config {
    networks {
      network_url = google_compute_network.vpc.id
    }
  }
}

resource "google_dns_record_set" "googleapis_vip" {
  project      = var.project_id
  managed_zone = google_dns_managed_zone.googleapis.name
  name         = local.google_api_vip_name
  type         = "A"
  ttl          = 300
  rrdatas      = local.google_api_vip_ips
}

resource "google_dns_record_set" "googleapis_wildcard" {
  project      = var.project_id
  managed_zone = google_dns_managed_zone.googleapis.name
  name         = "*.googleapis.com."
  type         = "CNAME"
  ttl          = 300
  rrdatas      = [local.google_api_vip_name]
}

# ---------------------------------------------------------------------------
# Firewall: default-deny egress, explicit allows
# ---------------------------------------------------------------------------
resource "google_compute_firewall" "allow_egress_google_apis" {
  project            = var.project_id
  name               = "${var.name_prefix}-allow-egress-google-apis"
  network            = google_compute_network.vpc.id
  direction          = "EGRESS"
  priority           = 1000
  destination_ranges = [local.google_api_vip_cidr]
  target_tags        = [local.gateway_network_tag]

  allow {
    protocol = "tcp"
    ports    = ["443"]
  }

  log_config { metadata = "INCLUDE_ALL_METADATA" }
}

resource "google_compute_firewall" "allow_egress_psa" {
  project            = var.project_id
  name               = "${var.name_prefix}-allow-egress-psa"
  network            = google_compute_network.vpc.id
  direction          = "EGRESS"
  priority           = 1000
  destination_ranges = ["${google_compute_global_address.psa.address}/${var.psa_prefix_length}"]
  target_tags        = [local.gateway_network_tag]

  allow {
    protocol = "tcp"
    ports    = ["5432", "6378", "6379"] # Cloud SQL Postgres, Memorystore TLS/plain
  }

  log_config { metadata = "INCLUDE_ALL_METADATA" }
}

# Only created when the client explicitly approves external (non-Google) providers.
resource "google_compute_firewall" "allow_egress_external_llm" {
  count              = var.enable_external_providers ? 1 : 0
  project            = var.project_id
  name               = "${var.name_prefix}-allow-egress-external-llm"
  network            = google_compute_network.vpc.id
  direction          = "EGRESS"
  priority           = 1100
  destination_ranges = var.external_provider_cidrs
  target_tags        = [local.gateway_network_tag]

  allow {
    protocol = "tcp"
    ports    = ["443"]
  }

  log_config { metadata = "INCLUDE_ALL_METADATA" }
}

resource "google_compute_firewall" "deny_all_egress" {
  project            = var.project_id
  name               = "${var.name_prefix}-deny-all-egress"
  network            = google_compute_network.vpc.id
  direction          = "EGRESS"
  priority           = 65000
  destination_ranges = ["0.0.0.0/0"]
  target_tags        = [local.gateway_network_tag]

  deny {
    protocol = "all"
  }

  log_config { metadata = "INCLUDE_ALL_METADATA" }
}

# ---------------------------------------------------------------------------
# Cloud NAT (only for approved external providers)
# ---------------------------------------------------------------------------
resource "google_compute_router" "router" {
  count   = var.enable_external_providers ? 1 : 0
  project = var.project_id
  name    = "${var.name_prefix}-router"
  region  = var.region
  network = google_compute_network.vpc.id
}

resource "google_compute_router_nat" "nat" {
  count                              = var.enable_external_providers ? 1 : 0
  project                            = var.project_id
  name                               = "${var.name_prefix}-nat"
  router                             = google_compute_router.router[0].name
  region                             = var.region
  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "LIST_OF_SUBNETWORKS"

  subnetwork {
    name                    = google_compute_subnetwork.gateway.id
    source_ip_ranges_to_nat = ["ALL_IP_RANGES"]
  }

  log_config {
    enable = true
    filter = "ALL"
  }
}
