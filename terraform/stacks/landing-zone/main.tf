/**
 * Stack: landing-zone
 * Composes all modules into one deployable LLM platform landing zone.
 * Environments (envs/dev, envs/prod) only pass variables – no logic there.
 */

locals {
  name_prefix = "${var.prefix}-${var.environment}"

  labels = merge(var.labels, {
    environment = var.environment
    workload    = "llm-gateway"
    managed-by  = "terraform"
  })

  required_apis = [
    "aiplatform.googleapis.com",
    "artifactregistry.googleapis.com",
    "bigquery.googleapis.com",
    "cloudkms.googleapis.com",
    "cloudtrace.googleapis.com",
    "compute.googleapis.com",
    "dns.googleapis.com",
    "iam.googleapis.com",
    "logging.googleapis.com",
    "modelarmor.googleapis.com",
    "monitoring.googleapis.com",
    "redis.googleapis.com",
    "run.googleapis.com",
    "secretmanager.googleapis.com",
    "servicenetworking.googleapis.com",
    "sqladmin.googleapis.com",
  ]
}

resource "google_project_service" "apis" {
  for_each                   = toset(local.required_apis)
  project                    = var.project_id
  service                    = each.value
  disable_on_destroy         = false
  disable_dependent_services = false
}

module "network" {
  source = "../../modules/network"

  project_id                = var.project_id
  region                    = var.region
  name_prefix               = local.name_prefix
  gateway_subnet_cidr       = var.gateway_subnet_cidr
  use_restricted_vip        = var.enable_vpc_sc
  enable_external_providers = var.enable_external_providers
  external_provider_cidrs   = var.external_provider_cidrs

  depends_on = [google_project_service.apis]
}

module "security" {
  source = "../../modules/security"

  project_id                     = var.project_id
  region                         = var.region
  name_prefix                    = local.name_prefix
  labels                         = local.labels
  kms_protection_level           = var.kms_protection_level
  external_provider_secret_names = keys(var.external_provider_secrets)

  depends_on = [google_project_service.apis]
}

module "iam" {
  source = "../../modules/iam"

  project_id                     = var.project_id
  name_prefix                    = local.name_prefix
  enable_vertex_data_access_logs = var.enable_vertex_data_access_logs

  depends_on = [google_project_service.apis]
}

module "data" {
  source = "../../modules/data"

  project_id            = var.project_id
  region                = var.region
  name_prefix           = local.name_prefix
  labels                = local.labels
  network_id            = module.network.network_id
  psa_connection_id     = module.network.psa_connection_id
  kms_key_id            = module.security.kms_key_id
  sql_tier              = var.sql_tier
  sql_high_availability = var.high_availability
  redis_tier            = var.high_availability ? "STANDARD_HA" : "BASIC"
  redis_memory_gb       = var.redis_memory_gb
  deletion_protection   = var.deletion_protection
}

module "model_armor" {
  source = "../../modules/model-armor"

  project_id                  = var.project_id
  location                    = var.model_armor_location
  template_id                 = "${local.name_prefix}-gateway-policy"
  prompt_injection_confidence = var.prompt_injection_confidence

  depends_on = [google_project_service.apis]
}

# ---------------------------------------------------------------------------
# Least-privilege: runtime SA can read ONLY the secrets it needs
# ---------------------------------------------------------------------------
locals {
  # ENV var name => secret_id
  gateway_secret_env = merge(
    {
      LITELLM_MASTER_KEY = module.security.master_key_secret_id
      LITELLM_SALT_KEY   = module.security.salt_key_secret_id
      DATABASE_URL       = module.data.database_url_secret_id
      REDIS_URL          = module.data.redis_url_secret_id
    },
    # e.g. { OPENAI_API_KEY = "<prefix>-openai-api-key" }
    { for name, env_var in var.external_provider_secrets : env_var => module.security.provider_key_secret_ids[name] },
  )

  gateway_secret_ids = concat(values(local.gateway_secret_env), [module.data.redis_ca_secret_id])
}

resource "google_secret_manager_secret_iam_member" "gateway" {
  for_each  = toset(local.gateway_secret_ids)
  project   = var.project_id
  secret_id = each.value
  role      = "roles/secretmanager.secretAccessor"
  member    = module.iam.gateway_sa_member
}

module "gateway" {
  source = "../../modules/gateway"

  project_id              = var.project_id
  region                  = var.region
  environment             = var.environment
  name_prefix             = local.name_prefix
  labels                  = local.labels
  kms_key_id              = module.security.kms_key_id
  service_account_email   = module.iam.gateway_sa_email
  network_name            = module.network.network_name
  subnet_name             = module.network.subnet_name
  network_tag             = module.network.gateway_network_tag
  gateway_image           = var.gateway_image
  otel_collector_image    = var.otel_collector_image
  otel_collector_config   = file("${path.module}/../../../gateway/otel/collector-config.yaml")
  min_instances           = var.min_instances
  max_instances           = var.max_instances
  vertex_location         = var.vertex_location
  model_armor_location    = var.model_armor_location
  model_armor_template_id = module.model_armor.template_id
  secret_env              = local.gateway_secret_env
  redis_ca_secret_id      = module.data.redis_ca_secret_id
  invoker_members         = var.invoker_members
  deletion_protection     = var.deletion_protection

  depends_on = [google_secret_manager_secret_iam_member.gateway]
}

module "observability" {
  source = "../../modules/observability"

  project_id           = var.project_id
  region               = var.region
  name_prefix          = local.name_prefix
  labels               = local.labels
  kms_key_id           = module.security.kms_key_id
  gateway_service_name = module.gateway.service_name
  audit_retention_days = var.audit_retention_days
  alert_emails         = var.alert_emails
}

module "vpc_sc" {
  source = "../../modules/vpc-sc"
  count  = var.enable_vpc_sc ? 1 : 0

  access_policy_id = var.access_policy_id
  project_number   = module.security.project_number
  name_prefix      = local.name_prefix
  dry_run          = var.vpc_sc_dry_run
}
