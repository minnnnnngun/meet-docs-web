// v4 (2026-12-16): 스트림 끝 신호에 실제로 쓴 속도(speed: fast | standard)를 함께 보낸다.
// v3 (2026-12-16): 요청에 stream: true가 있으면 정리 글을 생기는 대로 NDJSON으로 보낸다
//   (streamed). 인증·CORS·크기 제한은 그대로이고, stream이 없으면 예전처럼 JSON 한 번.
/** 요청 처리(외부 의존성은 Deps로 받아서 테스트에서 바꿔 끼운다). */
export interface Deps {
  allowedOrigins: string[];
  /** Firebase ID 토큰을 확인한다. 유효하지 않으면 null. */
  verifyToken(token: string): Promise<{ uid: string } | null>;
  /** 팀원인지(Firestore 규칙이 config/team 읽기를 팀원에게만 허용하는 것을 이용). */
  isTeamMember(token: string): Promise<boolean>;
  /**
   * Claude로 정리한 텍스트(JSON 배열 문자열).
   * [events]가 있으면 글이 생기는 대로 onDelta로 알리고, 처음부터 다시 쓰면 onReset을 부른다.
   */
  analyze(prompt: string, events?: StreamEvents): Promise<string>;
}

export interface StreamEvents {
  onDelta(text: string): void;
  onReset(): void;
  /** 실제로 쓴 속도(fast | standard). 끝 신호에 실어 보낸다. */
  onSpeed?(speed: string): void;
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
  let stream = false;
  try {
    const body = (await request.json()) as { prompt?: unknown; stream?: unknown };
    prompt = body.prompt;
    stream = body.stream === true;
  } catch {
    return json(400, { error: "bad json" }, h);
  }
  if (typeof prompt !== "string" || prompt.trim() === "") {
    return json(400, { error: "prompt required" }, h);
  }
  if (prompt.length > MAX_PROMPT_CHARS) return json(413, { error: "too large" }, h);

  if (stream) return streamed(prompt, deps, h);

  try {
    return json(200, { text: await deps.analyze(prompt) }, h);
  } catch (e) {
    console.error("claude failed", e);
    return json(502, { error: "claude failed" }, h);
  }
}

/**
 * 글이 생기는 대로 한 줄에 JSON 하나씩(NDJSON) 보낸다.
 * {"t": 이어 붙일 글} · {"reset": true}(지금까지 받은 글을 버림) ·
 * {"done": true, "text": 전체 글} · {"error": 이유}
 */
function streamed(prompt: string, deps: Deps, headers: Record<string, string>) {
  const { readable, writable } = new TransformStream<Uint8Array, Uint8Array>();
  const writer = writable.getWriter();
  const enc = new TextEncoder();
  const send = (obj: unknown) =>
    writer.write(enc.encode(JSON.stringify(obj) + "\n")).catch(() => {});

  (async () => {
    try {
      let speed: string | undefined;
      const text = await deps.analyze(prompt, {
        onDelta: (t) => void send({ t }),
        onReset: () => void send({ reset: true }),
        onSpeed: (s) => {
          speed = s;
        },
      });
      await send({ done: true, text, ...(speed ? { speed } : {}) });
    } catch (e) {
      console.error("claude failed", e);
      await send({ error: "claude failed" });
    } finally {
      await writer.close().catch(() => {});
    }
  })();

  return new Response(readable, {
    status: 200,
    headers: {
      ...headers,
      "Content-Type": "application/x-ndjson; charset=utf-8",
      "Cache-Control": "no-store",
    },
  });
}
