import { describe, expect, it, vi } from "vitest";
import { handle, type Deps } from "../src/handler";

const ORIGIN = "https://meetdocs-team-1212.web.app";

function deps(over: Partial<Deps> = {}): Deps {
  return {
    allowedOrigins: [ORIGIN],
    verifyToken: async (t) => (t === "good" ? { uid: "u1" } : null),
    isTeamMember: async () => true,
    analyze: async (prompt) => `[{"agenda":"${prompt}"}]`,
    ...over,
  };
}

function req(body: unknown, token?: string, origin = ORIGIN, method = "POST") {
  return new Request("https://worker.example/analyze", {
    method,
    headers: {
      Origin: origin,
      "Content-Type": "application/json",
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    body: method === "POST" ? JSON.stringify(body) : undefined,
  });
}

describe("handle", () => {
  it("answers CORS preflight only for allowed origins", async () => {
    const ok = await handle(req(null, undefined, ORIGIN, "OPTIONS"), deps());
    expect(ok.status).toBe(204);
    expect(ok.headers.get("Access-Control-Allow-Origin")).toBe(ORIGIN);
    const bad = await handle(req(null, undefined, "https://evil.com", "OPTIONS"), deps());
    expect(bad.status).toBe(403);
  });

  it("rejects requests without a valid Firebase login", async () => {
    expect((await handle(req({ prompt: "x" }), deps())).status).toBe(401);
    expect((await handle(req({ prompt: "x" }, "bad"), deps())).status).toBe(401);
  });

  it("rejects signed-in users who are not on the team", async () => {
    const analyze = vi.fn();
    const res = await handle(
      req({ prompt: "x" }, "good"),
      deps({ isTeamMember: async () => false, analyze }),
    );
    expect(res.status).toBe(403);
    expect(analyze).not.toHaveBeenCalled();
  });

  it("rejects empty or oversized prompts", async () => {
    expect((await handle(req({ prompt: "" }, "good"), deps())).status).toBe(400);
    const huge = "가".repeat(600_001);
    expect((await handle(req({ prompt: huge }, "good"), deps())).status).toBe(413);
  });

  it("returns Claude's text for team members", async () => {
    const res = await handle(req({ prompt: "예산" }, "good"), deps());
    expect(res.status).toBe(200);
    expect(res.headers.get("Access-Control-Allow-Origin")).toBe(ORIGIN);
    expect(await res.json()).toEqual({ text: '[{"agenda":"예산"}]' });
  });

  it("reports Claude failures as 502 so the app falls back to Gemini", async () => {
    const res = await handle(
      req({ prompt: "x" }, "good"),
      deps({ analyze: async () => { throw new Error("credit exhausted"); } }),
    );
    expect(res.status).toBe(502);
  });
});
