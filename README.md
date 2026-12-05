<div align="center">

# 🛡️ Enterprise AI Gateway & LLM Landing Zone on Google Cloud

**One private, governed, observable entry point for every LLM call in your organisation.**

![Terraform](https://img.shields.io/badge/IaC-Terraform-7B42BC?logo=terraform)
![GCP](https://img.shields.io/badge/Cloud-Google%20Cloud-4285F4?logo=googlecloud)
![LiteLLM](https://img.shields.io/badge/Gateway-LiteLLM-black)
![Model Armor](https://img.shields.io/badge/Guardrails-Model%20Armor-34A853)
![OpenTelemetry](https://img.shields.io/badge/Observability-OpenTelemetry-F5A800?logo=opentelemetry)
![License](https://img.shields.io/badge/License-MIT-green)

</div>

---

## 📑 Table of Contents
1. [Problem Statement](#-1-problem-statement)
2. [The Solution](#-2-the-solution)
3. [Architecture](#-3-architecture)
4. [How It Works (Request Flow)](#-4-how-it-works--request-flow)
5. [Security & Guardrails](#-5-security--guardrails)
6. [Observability & FinOps](#-6-observability--finops)
7. [Repository Structure](#-7-repository-structure)
8. [Deployment Guide](#-8-deployment-guide)
9. [Integrating Your Applications](#-9-integrating-your-applications)
10. [CI/CD Pipeline](#-10-cicd-pipeline)
11. [Day-2 Operations](#-11-day-2-operations)
12. [Design Decisions (ADRs)](#-12-design-decisions-adrs)
13. [Roadmap](#-13-roadmap)

---

## 🔥 1. Problem Statement

Most companies adopted Generative AI **team by team**. The result looks like this:

```
 App A ──(hard-coded OpenAI key)──────▶ api.openai.com
 App B ──(personal Gemini key)────────▶ Vertex AI
 App C ──(Claude key in .env file)────▶ api.anthropic.com
 Agent D ─(no limits, no logging)─────▶ ???
```

| Pain point | Business impact |
|---|---|
| 🔑 **API keys hard-coded** in apps, notebooks and `.env` files | Key leaks, impossible rotation, offboarding risk |
| 💸 **No central view of spend**: "Which team spent what last month?" | Surprise bills, no chargeback, no budget control |
| 🕵️ **No control over data**: customer PII sent to public endpoints | Regulatory exposure (DPDP Act, GDPR, sector regulators) |
| 🧨 **No guardrails**: prompt injection and jailbreaks reach the model directly | Data exfiltration, brand damage, unsafe outputs |
| 🔄 **Model lock-in**: model names hard-coded in every service | Each model retirement or price change means code changes in N apps |
| 📉 **No observability**: no latency, error or token metrics | Outages and quality regressions found by customers |
| 🧾 **No audit trail** | Cannot prove to auditors who used which model with which data |

The platform team knows it needs a gateway, but designing one that is **private, multi-team, secure and cost-controlled** takes time it does not have.

---

## 💡 2. The Solution

A **production-ready LLM Landing Zone**, fully defined in Terraform, that gives the organisation **one governed gateway** for all AI traffic:

```
 App A ─┐
 App B ─┼──▶ 🛡️ Enterprise AI Gateway ──▶ Vertex AI (Gemini, Model Garden)
 App C ─┤     • identity + virtual keys      (optional: approved external providers)
 Agent D┘     • guardrails in & out
              • budgets, quotas, routing, cache
              • traces, metrics, audit
```

| Capability | What you get |
|---|---|
| **Single entry point** | OpenAI-compatible API, so any SDK, LangChain, LangGraph or ADK app works with a 2-line change |
| **Private by design** | Internal-only Cloud Run, private VPC, private Google API access, optional VPC Service Controls |
| **Zero static credentials** | Attached service accounts, Workload Identity Federation for CI; SA keys blocked by policy |
| **Central guardrails** | Model Armor on **every prompt and response**: prompt injection, jailbreak, PII/secrets (SDP), toxicity, malicious URLs |
| **Model catalogue** | Apps use aliases (`chat-fast`, `chat-reasoning`), so the platform team swaps models without app changes |
| **Cost control** | Per-team budgets, TPM/RPM limits, model tiering, fallbacks, Redis response cache |
| **Observability** | OpenTelemetry traces, Cloud Monitoring dashboard and alerts, audit trail in BigQuery |
| **Compliance** | CMEK everywhere, regional data residency, Data Access audit logs, policy-as-code |

---

## 🏗️ 3. Architecture

### 3.1 High-level block diagram

```mermaid
flowchart LR
    subgraph CONSUMERS["👥 Consumer Applications (Cloud Run / GKE / VMs / on-prem via Interconnect)"]
        A1["RAG Service"]
        A2["AI Agent (ADK / LangGraph)"]
        A3["Internal Copilot / Batch Job"]
    end

    subgraph PERIMETER["🔒 VPC Service Controls Perimeter (optional)"]
        subgraph VPC["🌐 Private VPC – single region (data residency)"]
            subgraph CR["☁️ Cloud Run · INTERNAL_ONLY ingress · IAM run.invoker"]
                GW["🛡️ LiteLLM Gateway<br/>virtual keys · routing · fallbacks<br/>budgets · rate limits · cache"]
                OT["📡 OTel Collector<br/>(sidecar)"]
            end
            SQL[("🐘 Cloud SQL Postgres<br/>keys · teams · budgets · spend<br/>private IP · HA · CMEK")]
            RED[("⚡ Memorystore Redis<br/>cache · rate-limit counters<br/>AUTH + TLS")]
        end

        MA["🧱 Model Armor<br/>injection · jailbreak · PII/SDP<br/>RAI · malicious URLs"]
        VX["🤖 Vertex AI<br/>Gemini · Model Garden"]
        SM["🔐 Secret Manager<br/>(regional, CMEK)"]
        KMS["🗝️ Cloud KMS<br/>CMEK · rotation · HSM"]
        LOG["📜 Cloud Logging"]
        BQ[("📊 BigQuery<br/>audit + FinOps")]
        MON["📈 Cloud Monitoring<br/>dashboards · alerts"]
        TR["🔎 Cloud Trace"]
    end

    EXT["🌍 External LLM APIs<br/>(optional, via Cloud NAT,<br/>allow-listed)"]

    A1 & A2 & A3 -->|"ID token + virtual key<br/>OpenAI-compatible API"| GW
    GW -->|"sanitize prompt / response"| MA
    GW -->|"private Google APIs"| VX
    GW --> SQL
    GW --> RED
    GW -.->|"secrets at startup"| SM
    GW -->|"OTLP localhost"| OT
    OT --> TR
    OT --> MON
    GW -->|"structured logs"| LOG --> BQ
    KMS -.->|"encrypts"| SQL & SM & BQ
    GW -. "only if approved" .-> EXT
```

### 3.2 Network view

```mermaid
flowchart TB
    subgraph PROJECT["GCP Project: llm-landing-zone-<env>"]
        subgraph VPC["VPC: <prefix>-<env>-vpc"]
            SUB["Subnet: gateway-snet (10.x.0.0/24)<br/>Private Google Access ✔ · Flow logs ✔"]
            FW["Firewall (tag: llm-gateway)<br/>✔ allow 443 → Google API VIP<br/>✔ allow 5432/6378 → PSA range<br/>✖ deny all other egress"]
            DNS["Private DNS<br/>*.googleapis.com → restricted.googleapis.com"]
            PSA["Private Service Access (VPC peering)"]
            NAT["Cloud NAT (optional, external providers only)"]
        end
        CR["Cloud Run gateway<br/>Direct VPC egress: ALL_TRAFFIC"]
        SQL["Cloud SQL (private IP)"]
        RED["Memorystore (private)"]
    end
    CR --> SUB
    SUB --> FW
    SUB --> DNS
    PSA --> SQL
    PSA --> RED
    SUB --> PSA
    SUB -.-> NAT
```

### 3.3 Component summary

| Component | GCP service | Why |
|---|---|---|
| AI gateway | **LiteLLM** on **Cloud Run (gen2)** | OpenAI-compatible, virtual keys, budgets, routing; serverless autoscaling |
| Guardrails | **Model Armor** | GCP-native prompt and response sanitisation, regional |
| Models | **Vertex AI** | Gemini + Model Garden partner models, private access |
| State | **Cloud SQL for PostgreSQL** | Keys, teams, budgets, spend logs |
| Cache / limits | **Memorystore for Redis** | Response cache + shared counters across instances |
| Secrets | **Secret Manager** | Regional replication + CMEK |
| Encryption | **Cloud KMS** | CMEK, 90-day rotation, optional HSM |
| Telemetry | **OpenTelemetry → Cloud Trace / Managed Prometheus** | Vendor-neutral tracing |
| Audit | **Cloud Logging → BigQuery** | Long-term, queryable audit trail |
| Perimeter | **VPC Service Controls** | Exfiltration protection |
| IaC | **Terraform** + **Conftest/OPA**, **tflint**, **Checkov** | Reproducible, policy-checked infrastructure |
| CI/CD | **GitHub Actions** + **Workload Identity Federation** | Keyless deployments |

📘 More detail: [`docs/architecture.md`](docs/architecture.md)

---

## ⚙️ 4. How It Works – Request Flow

```mermaid
sequenceDiagram
    autonumber
    participant App as Consumer App
    participant CR as Cloud Run (IAM)
    participant GW as LiteLLM Gateway
    participant DB as Postgres / Redis
    participant MA as Model Armor
    participant VX as Vertex AI
    participant OBS as Logs / Traces / BigQuery

    App->>CR: POST /v1/chat/completions<br/>X-Serverless-Authorization: ID token<br/>Authorization: virtual key<br/>model: "chat-fast"
    CR->>CR: Internal network? run.invoker? (else 403)
    CR->>GW: forward request
    GW->>DB: Validate key · model allowed? · budget left? · TPM/RPM?
    alt over budget / not allowed
        GW-->>App: 401 / 429
    end
    GW->>MA: sanitizeUserPrompt
    alt injection / PII / unsafe
        MA-->>GW: MATCH_FOUND
        GW->>OBS: event=guardrail_blocked (no prompt text)
        GW-->>App: 400 Blocked by enterprise AI policy
    end
    GW->>DB: Cache lookup
    alt cache hit
        GW-->>App: cached response (0 tokens)
    end
    GW->>VX: generate (private API, retries, fallbacks)
    VX-->>GW: response
    GW->>MA: sanitizeModelResponse
    alt unsafe output / data leak
        GW-->>App: 400 Blocked
    end
    GW->>DB: record spend (tokens × price), cache response
    GW->>OBS: trace span + structured log (metadata only)
    GW-->>App: 200 OpenAI-compatible response
```

**In plain words:**
1. **Who are you?** Cloud Run checks the app's Google identity. Unknown callers never reach the gateway.
2. **What are you allowed to do?** The virtual key decides which models, how much budget and how many requests per minute.
3. **Is the input safe?** Model Armor checks for prompt injection, jailbreaks, PII and unsafe content.
4. **Can we answer cheaply?** Identical recent requests are served from cache.
5. **Call the model.** The gateway picks the real model behind the alias, retries and falls back if needed.
6. **Is the output safe?** Model Armor checks the response before the app receives it.
7. **Record everything.** Spend, latency and the guardrail verdict are recorded; prompt text is not.

---

## 🔐 5. Security & Guardrails

### Defence in depth

```mermaid
flowchart LR
    L1["1️⃣ Network<br/>Internal ingress<br/>VPC-SC · deny-egress"] --> L2["2️⃣ Identity<br/>IAM run.invoker<br/>no SA keys · WIF"]
    L2 --> L3["3️⃣ Entitlement<br/>virtual key · model allow-list<br/>budget · TPM/RPM"]
    L3 --> L4["4️⃣ Input guardrail<br/>Model Armor<br/>injection · PII · RAI"]
    L4 --> L5["5️⃣ Model<br/>Vertex AI via<br/>private API"]
    L5 --> L6["6️⃣ Output guardrail<br/>Model Armor<br/>leak · toxicity · URLs"]
    L6 --> L7["7️⃣ Audit<br/>BigQuery · Cloud Trace<br/>no prompt content"]
```

| Area | Control |
|---|---|
| **Input/output guardrails** | Model Armor template (Terraform): prompt injection & jailbreak, Sensitive Data Protection, hate/harassment/sexual/dangerous filters, malicious URIs. Runs on input **and** output, **fail-closed** |
| **Least privilege** | Dedicated runtime SA with 6 scoped roles; access granted **per secret**, not project-wide |
| **Keyless** | No service account keys anywhere (blocked by Conftest); CI uses WIF locked to this repo |
| **Encryption** | CMEK (Cloud KMS) for Cloud SQL, Secret Manager, Artifact Registry, BigQuery; TLS-only SQL; Redis AUTH + TLS |
| **Residency** | All resources in one region (`asia-south1` default); secrets use regional replication |
| **Policy-as-code** | `policies/terraform/security.rego` blocks public ingress, public invokers, SQL public IP, SA keys, primitive roles, global secrets |
| **Privacy** | `turn_off_message_logging`, prompts not stored in spend logs, OTel collector strips content attributes |
| **Supply chain** | Immutable image tags, Trivy scan (fail on CRITICAL), digest pinning recommended, CODEOWNERS |

📘 Full control matrix and compliance mapping: [`docs/security.md`](docs/security.md)

---

## 📊 6. Observability & FinOps

| Signal | Where | Examples |
|---|---|---|
| **Traces** | Cloud Trace (via OTel sidecar) | Per-request spans: auth → guardrail → model → guardrail |
| **Metrics** | Cloud Monitoring dashboard (Terraform) | RPS by status, p95 latency, instances, guardrail blocks |
| **Alerts** | Alert policies (Terraform) | 5xx rate, p95 latency, guardrail spike (possible attack) |
| **Audit** | BigQuery dataset (CMEK, partitioned) | Who called which model, when, verdicts |
| **Spend** | LiteLLM spend tables + BigQuery | Spend by team / key / model / feature |

**Cost levers:** team budgets · TPM/RPM limits · cheap-model-first aliases · fallbacks · Redis cache · scale-to-zero in dev.
📘 [`docs/finops.md`](docs/finops.md)

---

## 📁 7. Repository Structure

```
prj-ai-llm-Landingzone/
├── README.md                     ← you are here
├── Makefile                      ← one-line commands (init, plan, image, smoke…)
├── .github/
│   ├── workflows/
│   │   ├── terraform-ci.yml      ← fmt · validate · tflint · checkov · plan · conftest (PRs)
│   │   ├── terraform-apply.yml   ← apply on main, env approval for prod
│   │   └── gateway-build-deploy.yml ← test · build · Trivy · push · deploy
│   ├── CODEOWNERS
│   └── pull_request_template.md
├── terraform/
│   ├── bootstrap/                ← run once: state bucket + CI identity (WIF)
│   ├── modules/                  ← reusable, single-purpose building blocks
│   │   ├── network/              ← VPC, subnet, PSA, private DNS, firewall, NAT
│   │   ├── security/             ← KMS/CMEK, Secret Manager, service agents
│   │   ├── iam/                  ← runtime SA, least-privilege roles, audit logs
│   │   ├── data/                 ← Cloud SQL Postgres, Memorystore Redis
│   │   ├── model-armor/          ← guardrail template
│   │   ├── gateway/              ← Artifact Registry, Cloud Run (+OTel sidecar), invokers
│   │   ├── observability/        ← BigQuery audit sink, metrics, alerts, dashboard
│   │   └── vpc-sc/               ← optional service perimeter
│   ├── stacks/
│   │   └── landing-zone/         ← composes all modules (the "product")
│   └── envs/
│       ├── dev/                  ← backend + tfvars only, no logic
│       └── prod/
├── gateway/
│   ├── Dockerfile                ← LiteLLM base + config
│   ├── config/
│   │   ├── litellm-config.yaml   ← model catalogue, routing, cache, guardrails
│   │   ├── model_armor_guardrail.py ← pre/post-call guardrail hook
│   │   └── guardrail_core.py     ← pure, unit-tested logic
│   └── otel/collector-config.yaml
├── policies/terraform/           ← OPA/Conftest policy-as-code
├── examples/                     ← Python, LangChain, Node.js, cURL integrations
├── scripts/                      ← bootstrap, onboard-team, smoke-test
├── tests/gateway/                ← unit tests
└── docs/
    ├── architecture.md · security.md · integration-guide.md
    ├── runbook.md · finops.md · model-catalogue.md
    └── adr/                      ← architecture decision records
```

**Why this layout?** `modules` are reusable and testable on their own. The `stack` defines the product once. `envs` hold only configuration, so dev and prod can't drift in logic.

---

## 🚀 8. Deployment Guide

### 8.1 Prerequisites
| Tool | Version |
|---|---|
| Terraform | ≥ 1.6 |
| gcloud CLI | latest |
| Docker | latest |
| GCP | A dedicated project per environment, billing enabled, Owner (for bootstrap only) |
| Quotas | Vertex AI model quota in your region; confirm **Model Armor** and your chosen models are available in that region |

### 8.2 Deployment flow

```mermaid
flowchart LR
    B["0️⃣ Bootstrap<br/>state bucket + WIF"] --> P1["1️⃣ Phase 1<br/>APIs + KMS + Artifact Registry"]
    P1 --> IMG["2️⃣ Build & push<br/>gateway image"]
    IMG --> P2["3️⃣ Full apply<br/>network · data · gateway · obs"]
    P2 --> ON["4️⃣ Onboard teams<br/>virtual keys"]
    ON --> SM["5️⃣ Smoke test"]
```

### 8.3 Step by step

```bash
# 0. Clone
git clone https://github.com/parthaartifact/prj-ai-llm-Landingzone.git
cd prj-ai-llm-Landingzone
gcloud auth login && gcloud auth application-default login

# 1. Bootstrap (once per project) – creates the state bucket + keyless CI identity
./scripts/bootstrap.sh my-llm-lz-dev asia-south1

# 2. Configure the environment
cp terraform/envs/dev/terraform.tfvars.example terraform/envs/dev/terraform.tfvars
#    edit project_id, invoker_members, alert_emails, gateway_image …

# 3. Phase 1 – APIs + Artifact Registry (+ KMS it depends on)
make phase1 ENV=dev PROJECT=my-llm-lz-dev

# 4. Build and push the gateway image, then set gateway_image in tfvars
make image ENV=dev PROJECT=my-llm-lz-dev TAG=v0.1.0

# 5. Full deployment
make plan  ENV=dev PROJECT=my-llm-lz-dev
make apply ENV=dev PROJECT=my-llm-lz-dev

# 6. Outputs
terraform -chdir=terraform/envs/dev output
```

### 8.4 Key variables

| Variable | Default | Description |
|---|---|---|
| `region` / `vertex_location` / `model_armor_location` | `asia-south1` | Keep identical for residency |
| `high_availability` | `true` | Regional Cloud SQL + HA Redis |
| `min_instances` / `max_instances` | `1` / `20` | Gateway autoscaling |
| `invoker_members` | `[]` | Service accounts allowed to call the gateway |
| `kms_protection_level` | `SOFTWARE` | `HSM` for regulated prod |
| `enable_external_providers` | `false` | Allows NAT egress to approved provider CIDRs |
| `enable_vpc_sc` / `vpc_sc_dry_run` | `false` / `true` | Service perimeter (org-level permissions needed) |
| `prompt_injection_confidence` | `MEDIUM_AND_ABOVE` | Guardrail strictness |

---

## 🔌 9. Integrating Your Applications

> Most apps need **two changes**: `base_url` → gateway, `api_key` → virtual key.

### Step 1 – Platform team onboards the app
```bash
# a) add the app's service account to invoker_members (PR → apply)
# b) create a team with budget + model allow-list, and issue a virtual key
export GATEWAY_URL=$(terraform -chdir=terraform/envs/prod output -raw gateway_url)
export MASTER_KEY_SECRET=$(terraform -chdir=terraform/envs/prod output -raw master_key_secret_id)
./scripts/onboard-team.sh claims-team 500 claims-agent chat-fast,chat-reasoning 200000 300
```

### Step 2 – App team stores the key and switches the client

```python
import os, google.auth.transport.requests, google.oauth2.id_token
from openai import OpenAI

url   = os.environ["GATEWAY_URL"]
token = google.oauth2.id_token.fetch_id_token(google.auth.transport.requests.Request(), audience=url)

client = OpenAI(
    base_url=f"{url}/v1",                        # ← change 1
    api_key=os.environ["LLM_GATEWAY_KEY"],       # ← change 2 (virtual key from Secret Manager)
    default_headers={"X-Serverless-Authorization": f"Bearer {token}"},  # Cloud Run IAM
)

resp = client.chat.completions.create(
    model="chat-fast",                           # catalogue alias, not a vendor model name
    messages=[{"role": "user", "content": "Hello"}],
    extra_body={"metadata": {"feature": "claims-summary"}},  # cost attribution
)
```

### Integration patterns

| Your stack | How |
|---|---|
| Python / FastAPI | OpenAI SDK, see [`examples/python`](examples/python) |
| LangChain / LangGraph | `ChatOpenAI(base_url=…)`, see [`examples/langchain`](examples/langchain) |
| Google ADK agents | `LiteLlm` model wrapper pointed at the gateway |
| Node.js / TypeScript | OpenAI JS SDK, see [`examples/nodejs`](examples/nodejs) |
| Other projects / VPCs | Shared VPC, or internal ALB + Private Service Connect |
| On-premises | Interconnect / HA VPN → internal ALB |

### Handle these responses
| Code | Meaning | Action |
|---|---|---|
| `400` | Blocked by guardrail | Show a safe message, don't retry |
| `401/403` | Bad key / model not allowed / not an invoker | Contact the platform team |
| `429` | Rate limit or budget exceeded | Exponential backoff |
| `503` | Safety service unavailable (fail-closed) | Retry with backoff |

📘 Full guide with connectivity options and a go-live checklist: [`docs/integration-guide.md`](docs/integration-guide.md)

---

## 🔁 10. CI/CD Pipeline

```mermaid
flowchart LR
    PR["Pull Request"] --> S["fmt · validate<br/>tflint · checkov"]
    S --> PL["terraform plan<br/>(dev + prod)"]
    PL --> OPA["Conftest / OPA<br/>policy gate"]
    OPA --> RV["Code review<br/>CODEOWNERS"]
    RV --> M["Merge to main"]
    M --> AP["terraform apply<br/>dev → prod (manual approval)"]

    PR2["Gateway change"] --> T["ruff · pytest<br/>YAML validation"]
    T --> BLD["docker build"]
    BLD --> TV["Trivy scan<br/>(fail on CRITICAL)"]
    TV --> PUSH["push to Artifact Registry"]
    PUSH --> DEP["deploy revision --no-traffic"]
    DEP --> PROM["promote 100%"]
```

**GitHub secrets required:** `GCP_WIF_PROVIDER`, `GCP_CICD_SA`, `TF_STATE_BUCKET`, `TFVARS` (per environment), `AR_REPO`, `GATEWAY_SERVICE`.
Configure **GitHub Environments** (`dev`, `prod`) with required reviewers for prod.

---

## 🧰 11. Day-2 Operations

| Task | How | Doc |
|---|---|---|
| Add / swap a model | PR to `litellm-config.yaml`; aliases stay stable | [`model-catalogue.md`](docs/model-catalogue.md) |
| Onboard a team | `scripts/onboard-team.sh` | [`integration-guide.md`](docs/integration-guide.md) |
| Rotate master key | New secret version + new revision | [`runbook.md`](docs/runbook.md) |
| Rollback | `gcloud run services update-traffic --to-revisions=<prev>=100` | [`runbook.md`](docs/runbook.md) |
| Investigate guardrail spike | BigQuery audit query, block the key | [`runbook.md`](docs/runbook.md) |
| Monthly cost review | Spend by team/model/feature | [`finops.md`](docs/finops.md) |

---

## 🧭 12. Design Decisions (ADRs)

| ADR | Decision |
|---|---|
| [0001](docs/adr/0001-litellm-as-gateway.md) | LiteLLM self-hosted as the gateway |
| [0002](docs/adr/0002-cloud-run-internal-ingress.md) | Cloud Run, internal ingress, two-layer auth |
| [0003](docs/adr/0003-model-armor-fail-closed.md) | Model Armor guardrails, fail-closed |

---

## 🗺️ 13. Roadmap
- [ ] Semantic caching on a vector-capable Redis backend
- [ ] Internal ALB + Private Service Connect module for cross-project consumers
- [ ] Automated eval pipeline (golden set) gating model changes
- [ ] Multi-region DR (`envs/prod-dr`)
- [ ] Presidio / NeMo Guardrails option for multi-cloud deployments
- [ ] Looker Studio FinOps dashboard template

---

## ⚠️ Notes
- Model names in `litellm-config.yaml` are **examples**. Confirm current GA versions and regional availability in Vertex AI before deploying.
- Validate `terraform plan` in a sandbox project first. Provider resource schemas (especially newer ones like Model Armor) change between versions.
- Model Armor is a paid service; review pricing before enabling it on high-volume traffic.

## 📄 License
MIT – see [LICENSE](LICENSE).

<div align="center">
Built by <b>Parthasarathy T</b> · Cloud & AI Platform Engineer
</div>
