# syntax=docker/dockerfile:1.7
# ---------------------------------------------------------------------------
# LLM Gateway image = official LiteLLM proxy + our config + custom guardrails.
# Pin LITELLM_IMAGE to an immutable digest in production
#   e.g. ghcr.io/berriai/litellm@sha256:<digest>
# ---------------------------------------------------------------------------
ARG LITELLM_IMAGE=ghcr.io/berriai/litellm:main-stable
FROM ${LITELLM_IMAGE}

LABEL org.opencontainers.image.title="llm-gateway" \
      org.opencontainers.image.source="https://github.com/parthaartifact/prj-ai-llm-Landingzone" \
      org.opencontainers.image.description="Enterprise LLM gateway (LiteLLM) with Model Armor guardrails"

WORKDIR /app

# Gateway configuration + custom guardrail live side-by-side so LiteLLM can
# import "model_armor_guardrail.ModelArmorGuardrail" relative to the config.
COPY config/ /app/config/

ENV PYTHONUNBUFFERED=1 \
    PORT=4000

EXPOSE 4000

# The base image ENTRYPOINT starts the LiteLLM proxy; we only pass arguments.
CMD ["--config", "/app/config/litellm-config.yaml", "--port", "4000", "--num_workers", "4"]
