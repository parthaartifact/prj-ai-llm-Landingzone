# Architecture Deep Dive

## Design principles
1. **Single governed entry point**: every LLM call, from every app, passes one control point.
2. **Private by default**: no public ingress, no public IPs, Google APIs through private/restricted VIPs.
3. **Zero static credentials**: attached service accounts + Workload Identity Federation; SA keys forbidden by policy.
4. **Fail closed**: if the safety layer is down, requests are rejected.
5. **Everything as code**: Terraform, policy-as-code, config-as-code, reviewed through PRs.
6. **Residency**: compute, data, keys, secrets and logs are pinned to one region.

## Component responsibilities

| Layer | Component | Responsibility |
|---|---|---|
| Edge | Cloud Run ingress `INTERNAL_ONLY` + `roles/run.invoker` | Network + identity admission |
| Gateway | LiteLLM proxy | OpenAI-compatible API, virtual keys, routing, retries, fallbacks, budgets, rate limits, caching |
| Guardrails | Model Armor (template from Terraform) | Prompt injection/jailbreak, Sensitive Data Protection, RAI filters, malicious URLs – input **and** output |
| Models | Vertex AI (Gemini, Model Garden partner models) | Inference via private Google API access |
| State | Cloud SQL Postgres (private IP, CMEK, HA, PITR) | Keys, teams, budgets, spend logs, model config |
| Cache | Memorystore Redis (AUTH + TLS) | Response cache, cross-instance rate-limit counters |
| Secrets | Secret Manager (regional, CMEK) | Master key, salt key, DB/Redis URLs, optional provider keys |
| Crypto | Cloud KMS (90-day rotation, optional HSM) | CMEK for SQL, secrets, registry, BigQuery |
| Telemetry | OTel collector sidecar → Cloud Trace / Managed Prometheus | Per-request traces, no prompt content |
| Audit | Log sink → BigQuery (CMEK, partitioned) | Immutable audit trail + FinOps analytics |
| Perimeter | VPC Service Controls (optional) | Prevent data exfiltration via Google APIs |

## Request lifecycle (detailed)

1. App obtains an ID token for its service account (audience = gateway URL).
2. Cloud Run checks: internal network origin and the `run.invoker` IAM binding. Rejected otherwise (403).
3. LiteLLM validates the virtual key against Postgres (cached): key active, model alias allowed, budget remaining, TPM/RPM within limits (Redis counters).
4. **Pre-call guardrail**: prompt text sent to Model Armor `sanitizeUserPrompt`. Match → 400 + audit event.
5. Cache lookup in Redis → hit returns immediately (0 tokens billed).
6. Router selects the deployment for the alias; on error/timeouts retries, then follows `fallbacks`.
7. Vertex AI call through `restricted.googleapis.com` / `private.googleapis.com` (never the public internet).
8. **Post-call guardrail**: response sent to `sanitizeModelResponse`. Match → 400 + audit event.
9. Spend (tokens × price) written to Postgres; structured log → Cloud Logging → BigQuery; span → Cloud Trace.

## Scaling and availability

| Concern | Approach |
|---|---|
| Throughput | Cloud Run autoscaling (min 2 in prod), concurrency 80/instance, 4 workers |
| Cold start | `min_instances`, startup CPU boost |
| DB | Regional (HA) Cloud SQL, PITR 7 days |
| Cache | STANDARD_HA Redis with replica |
| Model outages | LiteLLM retries + cooldown + fallbacks across aliases / regions |
| Zero-downtime deploys | New revision deployed `--no-traffic`, then promoted |

## Multi-region (roadmap)
Deploy a second landing zone (`envs/prod-dr`) in another region within the same jurisdiction, with an internal cross-region load balancer and Cloud SQL cross-region replica.
