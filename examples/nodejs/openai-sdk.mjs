// npm i openai google-auth-library
import OpenAI from "openai";
import { GoogleAuth } from "google-auth-library";

const GATEWAY_URL = process.env.GATEWAY_URL;
const auth = new GoogleAuth();
const idClient = await auth.getIdTokenClient(GATEWAY_URL);
const idToken = await idClient.idTokenProvider.fetchIdToken(GATEWAY_URL);

const client = new OpenAI({
  baseURL: `${GATEWAY_URL}/v1`,
  apiKey: process.env.LLM_GATEWAY_KEY,
  defaultHeaders: { "X-Serverless-Authorization": `Bearer ${idToken}` },
});

const res = await client.chat.completions.create({
  model: "chat-fast",
  messages: [{ role: "user", content: "Say hello from Node.js" }],
});
console.log(res.choices[0].message.content);
