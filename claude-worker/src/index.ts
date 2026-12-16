import Anthropic from "@anthropic-ai/sdk";
import { createRemoteJWKSet, jwtVerify } from "jose";
import { handle } from "./handler";

export interface Env {
  ANTHROPIC_API_KEY: string;
  FIREBASE_PROJECT_ID: string;
  ALLOWED_ORIGINS: string;
  CLAUDE_MODEL: string;
}

// Firebase ID 토큰 서명 키(Google 공개키).
const jwks = createRemoteJWKSet(
  new URL(
    "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com",
  ),
);

const SYSTEM =
  "당신은 한국어 회의록을 정리하는 비서입니다. 사용자의 지시와 출력 형식을 정확히 따르고, " +
  "요청한 JSON 배열 외에는 아무것도 쓰지 마세요. 원문에 없는 내용을 지어내지 마세요.";

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const project = env.FIREBASE_PROJECT_ID;
    const client = new Anthropic({ apiKey: env.ANTHROPIC_API_KEY });
    return handle(request, {
      allowedOrigins: env.ALLOWED_ORIGINS.split(",").map((s) => s.trim()),

      async verifyToken(token) {
        try {
          const { payload } = await jwtVerify(token, jwks, {
            issuer: `https://securetoken.google.com/${project}`,
            audience: project,
          });
          return payload.sub ? { uid: payload.sub } : null;
        } catch {
          return null;
        }
      },

      // 보안 규칙상 config/team은 (이메일 인증된) 팀원만 읽을 수 있다.
      async isTeamMember(token) {
        const url =
          `https://firestore.googleapis.com/v1/projects/${project}` +
          "/databases/(default)/documents/config/team";
        const res = await fetch(url, { headers: { Authorization: `Bearer ${token}` } });
        return res.ok;
      },

      async analyze(prompt) {
        const run = (fast: boolean) =>
          client.beta.messages
            .stream(
              {
                model: env.CLAUDE_MODEL,
                max_tokens: 32000,
                betas: ["server-side-fallback-2026-07-01"],
                fallbacks: "default",
                output_config: { effort: "medium" },
                ...(fast ? { speed: "fast" as const } : {}),
                system: SYSTEM,
                messages: [{ role: "user", content: prompt }],
              },
              // 빠른 모드는 한도(429)에 걸리면 기다리지 않고 바로 일반 속도로 다시 한다.
              fast ? { maxRetries: 0 } : undefined,
            )
            .finalMessage();
        // 빠른 모드(같은 모델, 출력 속도만 빠름)로 먼저 하고, 실패하면 일반 속도로 한 번 더.
        let message;
        try {
          message = await run(true);
        } catch {
          message = await run(false);
        }
        if (message.stop_reason === "refusal") throw new Error("refused");
        if (message.stop_reason === "max_tokens") throw new Error("truncated");
        const text = message.content
          .map((b) => (b.type === "text" ? b.text : ""))
          .join("")
          .trim();
        if (!text) throw new Error("empty");
        return text;
      },
    });
  },
};
