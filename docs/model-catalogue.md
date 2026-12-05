# Model Catalogue

Applications **only** use aliases. The platform team maps each alias to the approved provider model.

| Alias | Current backing model (example) | Use for | Max data class |
|---|---|---|---|
| `chat-fast` | `vertex_ai/gemini-2.5-flash` | Default chat, extraction, classification | Confidential |
| `chat-reasoning` | `vertex_ai/gemini-2.5-pro` | Complex reasoning, agents | Confidential |
| `embed-default` | `vertex_ai/text-embedding-005` | RAG embeddings | Confidential |

> Model versions change frequently. Confirm current GA versions and regional availability in the Vertex AI docs before each update.

## Adding a model
1. PR to `gateway/config/litellm-config.yaml` + this table.
2. Security review (residency, data terms) and FinOps review (price).
3. Eval run against the golden set.
4. Merge → CI deploys.
