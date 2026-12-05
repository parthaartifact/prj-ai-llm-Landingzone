#!/usr/bin/env bash
# Onboard a consumer team: creates a LiteLLM team with a monthly budget and
# an allow-list of model aliases, then issues a virtual key for one app.
#
# Run by the PLATFORM team from inside the VPC (Cloud Shell w/ VPC, bastion,
# or a CI runner in the perimeter).
#
# Usage:
#   ./scripts/onboard-team.sh <team-alias> <monthly-budget-usd> <app-name> [models-csv] [tpm] [rpm]
# Example:
#   ./scripts/onboard-team.sh claims-team 500 claims-agent chat-fast,chat-reasoning 200000 300
set -euo pipefail

TEAM="${1:?team alias}"; BUDGET="${2:?monthly budget USD}"; APP="${3:?app name}"
MODELS="${4:-chat-fast,embed-default}"; TPM="${5:-100000}"; RPM="${6:-200}"
: "${GATEWAY_URL:?export GATEWAY_URL=https://<service>.run.app}"
: "${MASTER_KEY_SECRET:?export MASTER_KEY_SECRET=<prefix>-<env>-litellm-master-key}"

MASTER_KEY="$(gcloud secrets versions access latest --secret="$MASTER_KEY_SECRET")"
ID_TOKEN="$(gcloud auth print-identity-token --audiences="$GATEWAY_URL")"
MODELS_JSON="$(python3 -c 'import json,sys;print(json.dumps(sys.argv[1].split(",")))' "$MODELS")"

call() {
  curl -sS --fail-with-body -X POST "$GATEWAY_URL/$1" \
    -H "X-Serverless-Authorization: Bearer $ID_TOKEN" \
    -H "Authorization: Bearer $MASTER_KEY" \
    -H "Content-Type: application/json" -d "$2"
}

echo "==> Creating team $TEAM"
TEAM_ID="$(call team/new "{
  \"team_alias\": \"$TEAM\",
  \"models\": $MODELS_JSON,
  \"max_budget\": $BUDGET,
  \"budget_duration\": \"30d\",
  \"tpm_limit\": $TPM,
  \"rpm_limit\": $RPM,
  \"metadata\": {\"cost_center\": \"$TEAM\"}
}" | python3 -c 'import json,sys;print(json.load(sys.stdin)["team_id"])')"

echo "==> Issuing virtual key for $APP"
call key/generate "{
  \"team_id\": \"$TEAM_ID\",
  \"key_alias\": \"$TEAM-$APP\",
  \"models\": $MODELS_JSON,
  \"duration\": \"90d\",
  \"metadata\": {\"app\": \"$APP\"}
}" | python3 -c 'import json,sys;d=json.load(sys.stdin);print("\nVirtual key (store it in the APP project Secret Manager, never in code):\n"+d["key"])'
