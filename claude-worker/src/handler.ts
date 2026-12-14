/** 요청 처리(외부 의존성은 Deps로 받아서 테스트에서 바꿔 끼운다). */
export interface Deps {
  allowedOrigins: string[];
  /** Firebase ID 토큰을 확인한다. 유효하지 않으면 null. */
  verifyToken(token: string): Promise<{ uid: string } | null>;
  /** 팀원인지(Firestore 규칙이 config/team 읽기를 팀원에게만 허용하는 것을 이용). */
  isTeamMember(token: string): Promise<boolean>;
  /** Claude로 정리한 텍스트(JSON 배열 문자열). */
  analyze(prompt: string): Promise<string>;
}

/** 30분 회의 원문은 수만 자 — 그보다 훨씬 큰 요청은 비용을 막기 위해 거절한다. */
const MAX_PROMPT_CHARS = 600_000;

function cors(origin: string): Record<string, string> {
  return {
    "Access-Control-Allow-Origin": origin,
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Access-Control-Allow-Headers": "Authorization, Content-Type",
    "Access-Control-Max-Age": "86400",
    Vary: "Origin",
  };
}

function json(status: number, body: unknown, headers: Record<string, string>) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...headers, "Content-Type": "application/json; charset=utf-8" },
  });
}

export async function handle(request: Request, deps: Deps): Promise<Response> {
  const origin = request.headers.get("Origin") ?? "";
  if (!deps.allowedOrigins.includes(origin)) {
    return new Response("forbidden origin", { status: 403 });
  }
  const h = cors(origin);
  if (request.method === "OPTIONS") return new Response(null, { status: 204, headers: h });
  if (request.method !== "POST") return json(405, { error: "method" }, h);

  const token = (request.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
  const user = token ? await deps.verifyToken(token) : null;
  if (!user) return json(401, { error: "login required" }, h);
  if (!(await deps.isTeamMember(token))) return json(403, { error: "team only" }, h);

  let prompt: unknown;
  try {
    prompt = ((await request.json()) as { prompt?: unknown }).prompt;
  } catch {
    return json(400, { error: "bad json" }, h);
  }
  if (typeof prompt !== "string" || prompt.trim() === "") {
    return json(400, { error: "prompt required" }, h);
  }
  if (prompt.length > MAX_PROMPT_CHARS) return json(413, { error: "too large" }, h);

  try {
    return json(200, { text: await deps.analyze(prompt) }, h);
  } catch (e) {
    console.error("claude failed", e);
    return json(502, { error: "claude failed" }, h);
  }
}
