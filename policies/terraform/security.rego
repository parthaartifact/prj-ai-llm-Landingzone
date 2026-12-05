# Conftest policies evaluated against `terraform show -json tfplan`.
# Run: conftest test tfplan.json -p policies/terraform
package main

import rego.v1

resources contains r if {
	some r in input.resource_changes
	r.change.actions[_] != "delete"
}

# 1. LLM gateway must never be publicly reachable
deny contains msg if {
	some r in resources
	r.type == "google_cloud_run_v2_service"
	r.change.after.ingress == "INGRESS_TRAFFIC_ALL"
	msg := sprintf("%s: Cloud Run ingress must not be INGRESS_TRAFFIC_ALL", [r.address])
}

# 2. No public invokers
deny contains msg if {
	some r in resources
	r.type in {"google_cloud_run_v2_service_iam_member", "google_cloud_run_service_iam_member"}
	r.change.after.member in {"allUsers", "allAuthenticatedUsers"}
	msg := sprintf("%s: public invoker (%s) is forbidden", [r.address, r.change.after.member])
}

# 3. Cloud SQL must not have a public IP
deny contains msg if {
	some r in resources
	r.type == "google_sql_database_instance"
	some ipc in r.change.after.settings[_].ip_configuration
	ipc.ipv4_enabled == true
	msg := sprintf("%s: Cloud SQL public IP is forbidden", [r.address])
}

# 4. Cloud SQL must be CMEK-encrypted
deny contains msg if {
	some r in resources
	r.type == "google_sql_database_instance"
	not r.change.after_unknown.encryption_key_name
	not r.change.after.encryption_key_name
	msg := sprintf("%s: Cloud SQL must use CMEK", [r.address])
}

# 5. Service account keys are forbidden (use WIF / attached SAs)
deny contains msg if {
	some r in resources
	r.type == "google_service_account_key"
	msg := sprintf("%s: service account keys are forbidden", [r.address])
}

# 6. Primitive roles are forbidden
deny contains msg if {
	some r in resources
	r.type == "google_project_iam_member"
	r.change.after.role in {"roles/owner", "roles/editor", "roles/viewer"}
	msg := sprintf("%s: primitive role %s is forbidden", [r.address, r.change.after.role])
}

# 7. Secrets must be pinned to a region (data residency)
deny contains msg if {
	some r in resources
	r.type == "google_secret_manager_secret"
	count(r.change.after.replication[_].auto) > 0
	msg := sprintf("%s: secrets must use user_managed regional replication", [r.address])
}

# 8. Required labels on Cloud Run
warn contains msg if {
	some r in resources
	r.type == "google_cloud_run_v2_service"
	some label in {"environment", "cost-center", "owner"}
	not r.change.after.labels[label]
	msg := sprintf("%s: missing recommended label '%s'", [r.address, label])
}
