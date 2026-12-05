# ---------------------------------------------------------------------------
# Usage:  make <target> ENV=dev PROJECT=my-llm-lz-dev REGION=asia-south1
# ---------------------------------------------------------------------------
ENV     ?= dev
REGION  ?= asia-south1
PROJECT ?= $(shell gcloud config get-value project 2>/dev/null)
TF_DIR  := terraform/envs/$(ENV)
STATE_BUCKET ?= $(PROJECT)-tfstate
PREFIX  ?= llmlz
AR_REPO := $(REGION)-docker.pkg.dev/$(PROJECT)/$(PREFIX)-$(ENV)-images
TAG     ?= $(shell git rev-parse --short=12 HEAD 2>/dev/null || echo dev)

.PHONY: help init fmt validate plan apply phase1 image deploy-image test lint smoke

help:            ## Show targets
	@grep -E '^[a-zA-Z0-9_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN{FS=":.*?## "}{printf "  %-14s %s\n",$$1,$$2}'

init:            ## terraform init with remote state
	terraform -chdir=$(TF_DIR) init -backend-config="bucket=$(STATE_BUCKET)"

fmt:             ## Format all Terraform
	terraform fmt -recursive terraform

validate: init   ## Validate Terraform
	terraform -chdir=$(TF_DIR) validate

plan: init       ## Plan
	terraform -chdir=$(TF_DIR) plan -out=tfplan

apply:           ## Apply the saved plan
	terraform -chdir=$(TF_DIR) apply tfplan

phase1: init     ## First deploy only: create APIs, KMS and Artifact Registry so an image can be pushed
	terraform -chdir=$(TF_DIR) apply \
	  -target=module.landing_zone.google_project_service.apis \
	  -target=module.landing_zone.module.gateway.google_artifact_registry_repository.images

image:           ## Build & push the gateway image
	gcloud auth configure-docker $(REGION)-docker.pkg.dev --quiet
	docker build -t $(AR_REPO)/llm-gateway:$(TAG) gateway
	docker push $(AR_REPO)/llm-gateway:$(TAG)
	@echo "Set gateway_image = \"$(AR_REPO)/llm-gateway:$(TAG)\" in $(TF_DIR)/terraform.tfvars"

deploy-image:    ## Roll out a new image revision (after first apply)
	gcloud run deploy $(PREFIX)-$(ENV)-llm-gateway --region $(REGION) \
	  --image $(AR_REPO)/llm-gateway:$(TAG) --container litellm

test:            ## Unit tests
	pytest -q tests/gateway

lint:            ## Lint python
	ruff check gateway tests

smoke:           ## End-to-end smoke test (run from inside the VPC)
	./scripts/smoke-test.sh
