# Security & Compliance Controls

## Control matrix

| Threat / requirement | Control | Where |
|---|---|---|
| Hard-coded provider keys in apps | Apps get only virtual keys; provider credentials never leave the gateway | `gateway/config`, Secret Manager |
| Public exposure of the gateway | `INTERNAL_ONLY` ingress (validated in module) + Conftest deny rule | `modules/gateway`, `policies/` |
| Unauthorised callers | Cloud Run IAM (`run.invoker` allow-list) + virtual key | `invoker_members` |
| Prompt injection / jailbreak | Model Armor PI & jailbreak filter on every request | `modules/model-armor` |
| PII / secrets leaking to models or back to users | Model Armor Sensitive Data Protection on input **and** output | guardrail hooks |
| Toxic / unsafe content | Model Armor RAI filters (hate, harassment, sexual, dangerous) | template |
| Malicious links | Malicious URI filter | template |
| Excess spend / abuse | Per-team budget, TPM/RPM, global parallel limits | LiteLLM + Redis |
| Data exfiltration via Google APIs | VPC-SC perimeter + restricted VIP | `modules/vpc-sc` |
| Lateral movement / egress | Default-deny egress firewall, NAT only when approved | `modules/network` |
| Data at rest | CMEK on SQL, secrets, Artifact Registry, BigQuery; optional HSM | `modules/security` |
| Data in transit | TLS everywhere; SQL `ENCRYPTED_ONLY`; Redis TLS | `modules/data` |
| Credential theft | No SA keys (policy), WIF for CI, attached SA for runtime | `bootstrap`, `policies` |
| Supply chain | Immutable tags, Trivy scan, digest pinning, CODEOWNERS | CI |
| Audit | Data Access logs for Vertex AI, gateway logs → BigQuery (CMEK, 400-day default) | `modules/iam`, `modules/observability` |
| Prompt content in logs | `turn_off_message_logging`, OTel attribute stripping | config |

## Data residency
All regional resources use `var.region`. Choose a `vertex_location` that serves your approved models **in the same region**. If a model is only available elsewhere, document the exception (ADR) before adding it to the catalogue.

## Zero data retention
- Vertex AI: review Google Cloud's generative AI data governance terms. Disable any caching/abuse-monitoring logging options your contract allows, and record the decision in an ADR.
- External providers (if enabled): use enterprise tiers with zero-data-retention agreements only.

## Compliance mapping (starting point)
| Framework | Relevant controls |
|---|---|
| ISO/IEC 42001 | Inventory (model catalogue), risk controls (guardrails), monitoring, audit |
| NIST AI RMF | Govern (policies-as-code), Map (catalogue), Measure (evals/telemetry), Manage (runbook) |
| OWASP Top 10 for LLM Apps | Prompt injection, sensitive info disclosure, excessive agency (allow-lists), unbounded consumption (budgets) |
| India DPDP Act / GDPR | Residency, PII redaction, minimisation (no prompt logging), audit |

> This mapping is a starting point, not a certification. Validate with your compliance team.

## Reporting vulnerabilities
See [`SECURITY.md`](../SECURITY.md).
