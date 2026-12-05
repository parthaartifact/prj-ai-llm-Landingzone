"""LangChain / LangGraph apps: just point ChatOpenAI at the gateway.
pip install langchain-openai google-auth requests
"""
import os

import google.auth.transport.requests
import google.oauth2.id_token
from langchain_openai import ChatOpenAI

url = os.environ["GATEWAY_URL"]
token = google.oauth2.id_token.fetch_id_token(google.auth.transport.requests.Request(), audience=url)

llm = ChatOpenAI(
    model="chat-reasoning",
    base_url=f"{url}/v1",
    api_key=os.environ["LLM_GATEWAY_KEY"],
    default_headers={"X-Serverless-Authorization": f"Bearer {token}"},
    temperature=0,
)

print(llm.invoke("List three risks of hard-coding LLM API keys.").content)
