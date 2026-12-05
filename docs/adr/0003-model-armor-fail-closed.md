# ADR-0003: Model Armor guardrails, fail-closed

- **Status:** Accepted
- **Decision:** Apply a single Terraform-managed Model Armor template to every prompt and response via a gateway hook. If Model Armor is unavailable, reject the request (503).
- **Why:** Central enforcement means no app can opt out. GCP-native, regional, and covers injection, SDP/PII, RAI and URLs in one call.
- **Trade-offs:** Adds latency per call (measure in traces). Streaming responses are checked after completion, so for strict output control prefer non-streaming for sensitive use cases. Fail-closed reduces availability. `MODEL_ARMOR_FAIL_OPEN=true` is allowed only in dev.
- **Alternatives:** Presidio + NeMo Guardrails (cloud-agnostic; add when multi-cloud is needed).
