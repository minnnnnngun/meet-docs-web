// v2 (2026-12-16): 새 테스트. CLAUDE_EFFORT 값 읽기.
// v3 (2026-12-16): 기본값이 medium으로 바뀌었다.
import { describe, expect, it } from "vitest";
import { effortFrom } from "../src/index";

describe("effortFrom", () => {
  it("기본값은 medium", () => {
    expect(effortFrom(undefined)).toBe("medium");
    expect(effortFrom("")).toBe("medium");
    expect(effortFrom("weird")).toBe("medium");
  });
  it("low, high는 그대로", () => {
    expect(effortFrom("low")).toBe("low");
    expect(effortFrom(" HIGH ")).toBe("high");
  });
});
