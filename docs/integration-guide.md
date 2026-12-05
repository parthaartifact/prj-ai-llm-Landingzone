# Integration Guide – Connecting Your Application to the LLM Gateway

This guide is for **application teams** that want to use LLMs through the enterprise gateway.

## 1. What changes for you?

| Before | After |
|---|---|
| Each app holds its own OpenAI / Gemini / Claude API key | Apps hold **one virtual key** issued by the platform team |
| Apps call `api.openai.com` or Vertex AI directly | Apps call the **internal gateway URL** with the OpenAI-compatible API |
| Model names hard-coded (`gpt-4o`, `gemini-2.5-pro`) | Apps use **catalogue aliases** (`chat-fast`, `chat-reasoning`, `embed-default`) |
| No guardrails, no budget | PII, prompt-injection and content guardrails + budgets applied automatically |

In most codebases the change is **2 lines**: `base_url` and `api_key`.

## 2. Onboarding checklist

1. **Request access**: open a ticket or PR with team name, app name, expected monthly spend, models needed, data classification.
2. **Platform team** adds your app's service account to `invoker_members` in `terraform.tfvars` (PR → approval → apply).
3. **Platform team** runs `scripts/onboard-team.sh` → you receive a virtual key.
4. **You** store the key in **your own project's Secret Manager** and inject it as `LLM_GATEWAY_KEY`.
5. **You** make sure your workload can reach the gateway privately (see §3).
6. **You** switch `base_url` and test in dev, then prod.

## 3. Network connectivity (the gateway is internal-only)

| Your workload runs on | How to reach the gateway |
|---|---|
| Cloud Run (same project) | Direct VPC egress into the landing-zone VPC |
| Cloud Run / GKE / GCE in **another project** | Shared VPC with the landing-zone network, or include the project in the same VPC-SC perimeter. For cross-VPC designs, front the gateway with an internal Application Load Balancer + Private Service Connect (set `ingress = INGRESS_TRAFFIC_INTERNAL_LOAD_BALANCER`) |
| On-premises | Cloud Interconnect / HA VPN → internal ALB + PSC endpoint |
| Developer laptop | Not allowed directly – use a bastion / Cloud Workstations inside the VPC |

## 4. Authentication – two layers

```
X-Serverless-Authorization: Bearer <Google ID token of your service account>   # layer 1: Cloud Run IAM – WHO you are
Authorization:              Bearer <LiteLLM virtual key>                        # layer 2: team budget, quota, model allow-list
```

Why `X-Serverless-Authorization`? Cloud Run accepts the IAM identity token in this header, which leaves the standard `Authorization` header free for the OpenAI-compatible virtual key. So **standard OpenAI SDKs work unchanged**.

The ID token audience must be the gateway URL. Tokens are valid for about 1 hour: refresh them in long-running services.

## 5. Code examples

### Python (OpenAI SDK)
```python
import os, google.auth.transport.requests, google.oauth2.id_token
from openai import OpenAI

url = os.environ["GATEWAY_URL"]
token = google.oauth2.id_token.fetch_id_token(google.auth.transport.requests.Request(), audience=url)

client = OpenAI(
    base_url=f"{url}/v1",
    api_key=os.environ["LLM_GATEWAY_KEY"],
    default_headers={"X-Serverless-Authorization": f"Bearer {token}"},
)
resp = client.chat.completions.create(model="chat-fast", messages=[{"role": "user", "content": "Hello"}])
```

### LangChain / LangGraph
```python
from langchain_openai import ChatOpenAI
llm = ChatOpenAI(model="chat-reasoning", base_url=f"{url}/v1", api_key=key,
                 default_headers={"X-Serverless-Authorization": f"Bearer {token}"})
```

### Node.js, cURL
See [`examples/`](../examples).

### Google ADK / Vertex AI-native SDKs
Use ADK's LiteLLM model wrapper (`LiteLlm(model="openai/chat-fast", api_base=f"{url}/v1", api_key=key, extra_headers={...})`) so agent traffic also goes through the gateway.

## 6. Cost attribution (recommended)

Send metadata on each call so FinOps can attribute spend per feature:

```python
client.chat.completions.create(
    model="chat-fast", messages=[...],
    extra_body={"metadata": {"feature": "claims-summary", "trace_user": "<pseudonymous-user-id>"}},
)
```
Never send real names, emails or customer IDs in metadata.

## 7. Error codes you should handle

| HTTP | Meaning | What to do |
|---|---|---|
| 400 `Request blocked by enterprise AI policy` | Guardrail matched (PII, injection, unsafe content) | Show a friendly message; do **not** retry the same input |
| 401 / 403 | Invalid key, model not allowed, or service account not an invoker | Check the key and alias; ask the platform team |
| 429 | TPM/RPM limit or budget exceeded | Back off (exponential); request a higher quota |
| 503 | Safety service or provider unavailable (fail-closed) | Retry with backoff |

## 8. Go-live checklist
- [ ] Uses catalogue aliases only
- [ ] Key stored in Secret Manager, not in code or env files
- [ ] Handles 400/429/503 gracefully
- [ ] Sends `feature` metadata
- [ ] Load-tested within your TPM/RPM quota
