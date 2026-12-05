#!/usr/bin/env bash
# One-time bootstrap: remote state bucket + CI/CD identity (WIF).
# Usage: ./scripts/bootstrap.sh <project-id> [region]
set -euo pipefail
PROJECT_ID="${1:?project id required}"
REGION="${2:-asia-south1}"

gcloud config set project "$PROJECT_ID"
cd "$(dirname "$0")/../terraform/bootstrap"
terraform init -input=false
terraform apply -input=false -var="project_id=${PROJECT_ID}" -var="region=${REGION}"

echo
echo "Add these as GitHub repository/environment secrets:"
echo "  TF_STATE_BUCKET  = $(terraform output -raw state_bucket)"
echo "  GCP_CICD_SA      = $(terraform output -raw cicd_service_account)"
echo "  GCP_WIF_PROVIDER = $(terraform output -raw workload_identity_provider)"
