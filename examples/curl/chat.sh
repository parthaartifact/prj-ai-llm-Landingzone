#!/usr/bin/env bash
# export GATEWAY_URL=https://...run.app LLM_GATEWAY_KEY=sk-...
set -euo pipefail
curl -sS "$GATEWAY_URL/v1/chat/completions" \
  -H "X-Serverless-Authorization: Bearer $(gcloud auth print-identity-token --audiences="$GATEWAY_URL")" \
  -H "Authorization: Bearer $LLM_GATEWAY_KEY" \
  -H "Content-Type: application/json" \
  -d '{"model":"chat-fast","messages":[{"role":"user","content":"Hello gateway"}]}'
