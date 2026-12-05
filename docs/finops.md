# FinOps – Controlling LLM Spend

## Levers built into the landing zone
| Lever | How |
|---|---|
| **Visibility** | Spend per key/team/model in Postgres; logs in BigQuery for dashboards (Looker Studio) |
| **Hard limits** | Team `max_budget` + `budget_duration`, TPM/RPM per team/key |
| **Model tiering** | Default alias `chat-fast`; `chat-reasoning` only where allowed |
| **Fallbacks** | Use the cheaper model when the premium model fails |
| **Caching** | Exact-match Redis cache (TTL 1h). Repeated prompts cost 0 tokens |
| **Semantic caching** | Optional: switch to `redis-semantic` with a Redis backend that supports vector search (e.g. Memorystore with vector search or Redis Stack on GKE). Measure the hit rate vs. wrong-answer risk first |
| **Right-sizing** | `min_instances=0` in dev; HA only in prod |

## Monthly report (retainer deliverable)
1. Spend by team / model / feature vs budget
2. Cache hit rate and estimated savings
3. Top 10 most expensive features → optimisation actions (prompt compression, smaller model, batch)
4. Guardrail block trend and false-positive review
5. Upcoming model deprecations
