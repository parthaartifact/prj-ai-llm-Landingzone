"""
Pure, dependency-free helpers used by the Model Armor guardrail.
Kept separate so they can be unit-tested without LiteLLM or GCP credentials.
"""

from __future__ import annotations

from typing import Any

MATCH_FOUND = "MATCH_FOUND"


def evaluate_sanitization_result(result: dict) -> tuple[bool, list[str]]:
    """Return (blocked, [matched filter names]) from a Model Armor response."""
    sanitization = (result or {}).get("sanitizationResult", {}) or {}
    if sanitization.get("filterMatchState") != MATCH_FOUND:
        return False, []

    reasons: list[str] = []
    for name, filter_result in (sanitization.get("filterResults") or {}).items():
        if MATCH_FOUND in _collect_states(filter_result):
            reasons.append(name)
    return True, sorted(reasons) or ["unspecified"]


def _collect_states(node: Any) -> list[str]:
    """Recursively collect every matchState value in a filter-result subtree."""
    states: list[str] = []
    if isinstance(node, dict):
        for key, value in node.items():
            if key == "matchState" and isinstance(value, str):
                states.append(value)
            else:
                states.extend(_collect_states(value))
    elif isinstance(node, list):
        for item in node:
            states.extend(_collect_states(item))
    return states


def extract_prompt_text(data: dict, max_chars: int = 50_000) -> str:
    """Concatenate user/system/tool message text from an OpenAI-style request."""
    parts: list[str] = []
    for msg in data.get("messages") or []:
        content = msg.get("content")
        if isinstance(content, str):
            parts.append(content)
        elif isinstance(content, list):  # multimodal / content-parts format
            parts.extend(p.get("text", "") for p in content if isinstance(p, dict) and p.get("type") == "text")
    if not parts and isinstance(data.get("prompt"), str):
        parts.append(data["prompt"])
    return "\n".join(p for p in parts if p)[:max_chars]


def extract_response_text(response: Any, max_chars: int = 50_000) -> str:
    """Extract assistant text from a LiteLLM ModelResponse or plain dict."""
    try:
        choices = response.choices if hasattr(response, "choices") else response.get("choices", [])
        texts = []
        for choice in choices or []:
            message = choice.message if hasattr(choice, "message") else choice.get("message", {})
            content = message.content if hasattr(message, "content") else (message or {}).get("content")
            if isinstance(content, str):
                texts.append(content)
        return "\n".join(texts)[:max_chars]
    except Exception:
        return ""
