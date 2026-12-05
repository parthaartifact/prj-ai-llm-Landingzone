"""
Model Armor guardrail for the LiteLLM gateway.

Every prompt (pre_call) and every model response (post_call) is sent to
Google Cloud Model Armor using the template created by Terraform. If Model
Armor reports a match (prompt injection / jailbreak, sensitive data, RAI
category, malicious URL) the request is blocked with HTTP 400 and a
structured audit log line is written (event=guardrail_blocked).

Design choices
--------------
* Fail-closed by default (MODEL_ARMOR_FAIL_OPEN=false): if Model Armor is
  unreachable, the request is rejected – safer for regulated workloads.
* Prompt/response text is NEVER logged – only verdicts and metadata.
* Authentication uses the Cloud Run service account (ADC) – no keys.
"""

from __future__ import annotations

import json
import logging
import os
import sys
from typing import Any, Optional

import google.auth
import google.auth.transport.requests
import httpx
from fastapi import HTTPException
from litellm.integrations.custom_guardrail import CustomGuardrail

# LiteLLM loads this file by path; make sibling modules importable.
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from guardrail_core import evaluate_sanitization_result, extract_prompt_text, extract_response_text  # noqa: E402

logger = logging.getLogger("model_armor_guardrail")
_SCOPES = ["https://www.googleapis.com/auth/cloud-platform"]


class ModelArmorGuardrail(CustomGuardrail):
    def __init__(self, **kwargs: Any) -> None:
        self.project = os.environ["MODEL_ARMOR_PROJECT"]
        self.location = os.environ["MODEL_ARMOR_LOCATION"]
        self.template_id = os.environ["MODEL_ARMOR_TEMPLATE_ID"]
        self.fail_open = os.getenv("MODEL_ARMOR_FAIL_OPEN", "false").lower() == "true"
        self.base_url = (
            f"https://modelarmor.{self.location}.rep.googleapis.com/v1/"
            f"projects/{self.project}/locations/{self.location}/templates/{self.template_id}"
        )
        self._credentials, _ = google.auth.default(scopes=_SCOPES)
        self._client = httpx.AsyncClient(timeout=httpx.Timeout(10.0))
        super().__init__(**kwargs)

    # ------------------------------------------------------------------ utils
    def _token(self) -> str:
        if not self._credentials.valid:
            self._credentials.refresh(google.auth.transport.requests.Request())
        return self._credentials.token

    async def _sanitize(self, method: str, body: dict) -> dict:
        resp = await self._client.post(
            f"{self.base_url}:{method}",
            headers={"Authorization": f"Bearer {self._token()}"},
            json=body,
        )
        resp.raise_for_status()
        return resp.json()

    @staticmethod
    def _audit(stage: str, user_api_key_dict: Any, reasons: list[str], model: Optional[str]) -> None:
        logger.warning(
            json.dumps(
                {
                    "event": "guardrail_blocked",
                    "stage": stage,
                    "reasons": reasons,
                    "model": model,
                    "team_id": getattr(user_api_key_dict, "team_id", None),
                    "key_alias": getattr(user_api_key_dict, "key_alias", None),
                }
            )
        )

    async def _check(self, stage: str, method: str, body: dict, user_api_key_dict: Any, model: Optional[str]) -> None:
        try:
            result = await self._sanitize(method, body)
        except Exception as exc:  # network / auth / quota errors
            logger.error(json.dumps({"event": "guardrail_error", "stage": stage, "error": type(exc).__name__}))
            if self.fail_open:
                return
            raise HTTPException(status_code=503, detail="Safety service unavailable – request rejected (fail-closed).")

        blocked, reasons = evaluate_sanitization_result(result)
        if blocked:
            self._audit(stage, user_api_key_dict, reasons, model)
            raise HTTPException(
                status_code=400,
                detail={"error": "Request blocked by enterprise AI policy", "stage": stage, "categories": reasons},
            )

    # ------------------------------------------------------------------ hooks
    async def async_pre_call_hook(self, user_api_key_dict, cache, data: dict, call_type: str):
        if call_type not in ("completion", "acompletion", "text_completion", "atext_completion"):
            return data
        text = extract_prompt_text(data)
        if text:
            await self._check(
                "input", "sanitizeUserPrompt", {"userPromptData": {"text": text}}, user_api_key_dict, data.get("model")
            )
        return data

    async def async_post_call_success_hook(self, data: dict, user_api_key_dict, response):
        text = extract_response_text(response)
        if text:
            await self._check(
                "output", "sanitizeModelResponse", {"modelResponseData": {"text": text}}, user_api_key_dict, data.get("model")
            )
        return response
