import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "gateway" / "config"))

from guardrail_core import (  # noqa: E402
    evaluate_sanitization_result,
    extract_prompt_text,
    extract_response_text,
)


def test_no_match_is_allowed():
    blocked, reasons = evaluate_sanitization_result(
        {"sanitizationResult": {"filterMatchState": "NO_MATCH_FOUND", "filterResults": {}}}
    )
    assert blocked is False
    assert reasons == []


def test_prompt_injection_is_blocked():
    result = {
        "sanitizationResult": {
            "filterMatchState": "MATCH_FOUND",
            "filterResults": {
                "pi_and_jailbreak": {"piAndJailbreakFilterResult": {"matchState": "MATCH_FOUND"}},
                "csam": {"csamFilterFilterResult": {"matchState": "NO_MATCH_FOUND"}},
            },
        }
    }
    blocked, reasons = evaluate_sanitization_result(result)
    assert blocked is True
    assert reasons == ["pi_and_jailbreak"]


def test_match_without_details_still_blocks():
    blocked, reasons = evaluate_sanitization_result({"sanitizationResult": {"filterMatchState": "MATCH_FOUND"}})
    assert blocked is True
    assert reasons == ["unspecified"]


def test_extract_prompt_text_handles_content_parts():
    data = {
        "messages": [
            {"role": "system", "content": "You are helpful."},
            {"role": "user", "content": [{"type": "text", "text": "Hello"}, {"type": "image_url", "image_url": {}}]},
        ]
    }
    assert extract_prompt_text(data) == "You are helpful.\nHello"


def test_extract_response_text_from_dict():
    response = {"choices": [{"message": {"content": "Hi there"}}]}
    assert extract_response_text(response) == "Hi there"
