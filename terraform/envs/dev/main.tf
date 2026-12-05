module "landing_zone" {
  source = "../../stacks/landing-zone"

  project_id                     = var.project_id
  prefix                         = var.prefix
  environment                    = var.environment
  region                         = var.region
  vertex_location                = var.vertex_location
  model_armor_location           = var.model_armor_location
  gateway_image                  = var.gateway_image
  gateway_subnet_cidr            = var.gateway_subnet_cidr
  high_availability              = var.high_availability
  sql_tier                       = var.sql_tier
  redis_memory_gb                = var.redis_memory_gb
  min_instances                  = var.min_instances
  max_instances                  = var.max_instances
  kms_protection_level           = var.kms_protection_level
  invoker_members                = var.invoker_members
  alert_emails                   = var.alert_emails
  enable_external_providers      = var.enable_external_providers
  external_provider_cidrs        = var.external_provider_cidrs
  external_provider_secrets      = var.external_provider_secrets
  enable_vpc_sc                  = var.enable_vpc_sc
  access_policy_id               = var.access_policy_id
  vpc_sc_dry_run                 = var.vpc_sc_dry_run
  deletion_protection            = var.deletion_protection
  labels                         = var.labels
}
