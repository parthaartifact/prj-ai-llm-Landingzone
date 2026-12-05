# ADR-0001: LiteLLM proxy as the AI gateway

- **Status:** Accepted
- **Context:** We need an OpenAI-compatible gateway with virtual keys, budgets, routing, fallbacks and caching across Vertex AI and optional external providers.
- **Options:** LiteLLM (OSS, self-hosted), Portkey, Apigee/APIM AI policies, Kong AI Gateway, custom build.
- **Decision:** LiteLLM self-hosted on Cloud Run.
- **Why:** Open source (no per-request fee), runs fully inside our VPC (no third-party data path), supports OpenAI-compatible APIs and 100+ providers, has virtual keys/budgets/teams built in, and supports custom guardrail hooks.
- **Consequences:** We own upgrades and patching (pin image digests, monthly upgrade cadence). Enterprise SSO for the admin UI is not used (UI disabled; API-only admin). If the client already standardises on Apigee, put Apigee in front for API-product management.
