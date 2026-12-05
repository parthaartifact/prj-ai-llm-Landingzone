"""
Call the enterprise LLM gateway with the standard OpenAI Python SDK.

Two credentials are sent:
  * X-Serverless-Authorization: Google ID token of the app's service account
    (Cloud Run IAM – proves WHO is calling, no secret involved)
  * Authorization: the team's LiteLLM virtual key (budget, quota, model allow-list)

pip install openai google-auth requests
"""

import os

import google.auth.transport.requests
import google.oauth2.id_token
from openai import OpenAI

GATEWAY_URL = os.environ["GATEWAY_URL"]          # https://<service>-<hash>.<region>.run.app
VIRTUAL_KEY = os.environ["LLM_GATEWAY_KEY"]      # injected from Secret Manager


def gateway_client() -> OpenAI:
    id_token = google.oauth2.id_token.fetch_id_token(
        google.auth.transport.requests.Request(), audience=GATEWAY_URL
    )
    return OpenAI(
        base_url=f"{GATEWAY_URL}/v1",
        api_key=VIRTUAL_KEY,
        default_headers={"X-Serverless-Authorization": f"Bearer {id_token}"},
    )


if __name__ == "__main__":
    client = gateway_client()  # ID tokens last ~1h: create per job or refresh periodically

    chat = client.chat.completions.create(
        model="chat-fast",  # catalogue alias, NOT a provider model name
        messages=[{"role": "user", "content": "Summarise the benefits of an AI gateway in 2 lines."}],
        extra_body={"metadata": {"feature": "demo", "trace_user": "user-123"}},  # cost attribution
    )
    print(chat.choices[0].message.content)

    emb = client.embeddings.create(model="embed-default", input=["hello world"])
    print(len(emb.data[0].embedding), "dims")
