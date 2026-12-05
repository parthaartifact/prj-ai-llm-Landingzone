# ADR-0002: Cloud Run with internal ingress and two-layer auth

- **Status:** Accepted
- **Decision:** Run the gateway on Cloud Run (gen2) with `INTERNAL_ONLY` ingress, Direct VPC egress, `run.invoker` allow-list, and LiteLLM virtual keys.
- **Why:** Serverless ops, autoscaling, sidecar support for OTel, no cluster to manage. Two-layer auth separates **identity** (IAM) from **entitlement** (budget/models). The `X-Serverless-Authorization` header keeps OpenAI SDKs compatible.
- **Alternatives:** GKE Autopilot (choose when the client already runs GKE or needs >60 min requests, custom networking or GPU-hosted models).
