# Integration examples

| Example | Use when |
|---|---|
| `python/openai_sdk.py` | Any Python service (FastAPI, Cloud Run, GKE, batch jobs) |
| `langchain/langchain_example.py` | LangChain / LangGraph / agent frameworks |
| `nodejs/openai-sdk.mjs` | Node.js / TypeScript backends |
| `curl/chat.sh` | Quick manual test from inside the VPC |

All examples need `GATEWAY_URL` and `LLM_GATEWAY_KEY` and must run with a
service account listed in `invoker_members`. See `docs/integration-guide.md`.
