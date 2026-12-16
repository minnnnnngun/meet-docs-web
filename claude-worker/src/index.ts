// v2 (2026-12-16): 생각 수준(effort)을 CLAUDE_EFFORT로 정하고 기본값을 "low"로 낮췄다.
//   회의록 정리는 깊은 추론이 필요 없어 품질 차이는 작고, 생각 토큰이 줄어 응답이 빨라진다.
//   품질이 아쉬우면 wrangler.toml에서 CLAUDE_EFFORT = "medium"으로 되돌리면 된다(v1 동작).
// v3 (2026-12-16): 품질을 유지하려고 기본값을 다시 "medium"으로 했다(속도는 빠른 모드와
//   스트리밍으로 줄인다). 정리 글을 finalMessage()까지 기다리지 않고 생기는 대로
//   브라우저에 보낸다(events.onDelta → handler의 NDJSON 스트림). 빠른 모드가 실패해
//   일반 속도로 다시 할 때는 onReset으로 보낸 글을 버리게 알린다.
// v4 (2026-12-16): 실제로 쓴 속도를 onSpeed로 알려, 앱이 회의별로 기록하게 한다.
import Anthropic from "@anthropic-ai/sdk";
import { createRemoteJWKSet, jwtVerify } from "jose";
import { handle } from "./handler";

export interface Env {
  ANTHROPIC_API_KEY: string;
  FIREBASE_PROJECT_ID: string;
  ALLOWED_ORIGINS: string;
  CLAUDE_MODEL: string;
  /** low | medium | high. 없거나 잘못된 값이면 medium. */
  CLAUDE_EFFORT?: string;
}

type Effort = "low" | "medium" | "high";

export function effortFrom(value: string | undefined): Effort {
  const v = (value ?? "").trim().toLowerCase();
  return v === "low" || v === "high" ? v : "medium";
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
    const effort = effortFrom(env.CLAUDE_EFFORT);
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

      async analyze(prompt, events) {
        const run = (fast: boolean) => {
          const stream = client.beta.messages.stream(
              {
                model: env.CLAUDE_MODEL,
                max_tokens: 32000,
                betas: ["server-side-fallback-2026-07-01"],
                fallbacks: "default",
                output_config: { effort },
                ...(fast ? { speed: "fast" as const } : {}),
                system: SYSTEM,
                messages: [{ role: "user", content: prompt }],
              },
              // 빠른 모드는 한도(429)에 걸리면 기다리지 않고 바로 일반 속도로 다시 한다.
              fast ? { maxRetries: 0 } : undefined,
          );
          if (events) stream.on("text", (t) => events.onDelta(t));
          return stream.finalMessage();
        };
        // 빠른 모드(같은 모델, 출력 속도만 빠름)로 먼저 하고, 실패하면 일반 속도로 한 번 더.
        let message;
        let fast = true;
        try {
          message = await run(true);
        } catch {
          events?.onReset(); // 빠른 모드에서 보낸 글은 버리고 처음부터 다시 쓴다.
          fast = false;
          message = await run(false);
        }
        // 응답이 알려 준 속도를 우선한다(빠른 모드를 청해도 일반 속도로 처리될 수 있다).
        events?.onSpeed?.(message.usage?.speed ?? (fast ? "fast" : "standard"));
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
