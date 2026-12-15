// 버서커 회의록 HWP 양식(berserker-form.hwp)의 표 칸을 채워 HWP 파일 바이트로 돌려준다.
// 엔진은 rhwp(@rhwp/core, MIT, RHWP-LICENSE.txt)다. 용량이 커서 HWP로 내보낼 때만 불러온다.
import init, { HwpDocument } from './rhwp.js';

let ready = null;

function load() {
  ready ??= (async () => {
    await init({ module_or_path: new URL('./rhwp_bg.wasm', import.meta.url) });
    const res = await fetch(new URL('./berserker-form.hwp', import.meta.url));
    if (!res.ok) throw new Error(`양식 파일을 불러오지 못했습니다 (${res.status})`);
    return new Uint8Array(await res.arrayBuffer());
  })().catch((e) => {
    ready = null; // 다음 번에 다시 시도한다.
    throw e;
  });
  return ready;
}

const norm = (s) => String(s ?? '').replace(/\s+/g, '');

// 첫 구역 첫 문단에서 표 컨트롤을 찾는다.
function findTable(doc) {
  for (let c = 0; c < 16; c++) {
    try {
      const dims = JSON.parse(doc.getTableDimensions(0, 0, c));
      return { control: c, cellCount: dims.cellCount };
    } catch (_) {
      // 표가 아닌 컨트롤(구역·단 정의 등)은 건너뛴다.
    }
  }
  throw new Error('양식에서 표를 찾지 못했습니다');
}

function cellText(doc, control, cell) {
  const count = doc.getCellParagraphCount(0, 0, control, cell);
  let text = '';
  for (let p = 0; p < count; p++) {
    text += doc.getTextInCell(0, 0, control, cell, p, 0, 9999);
  }
  return text;
}

function writeCell(doc, control, cell, text) {
  const lines = String(text).split('\n');
  let para = 0;
  lines.forEach((line, i) => {
    if (i > 0) {
      const end = doc.getCellParagraphLength(0, 0, control, cell, para);
      doc.splitParagraphInCell(0, 0, control, cell, para, end);
      para++;
    }
    if (line) doc.insertTextInCell(0, 0, control, cell, para, 0, line);
  });
}

/// fields: {"일시": "...", "참석자": "...", ...} — 키는 양식 왼쪽 칸 이름(공백 무시).
/// 이름 칸 바로 오른쪽 칸에 값을 쓴다.
export async function fillHwp(fieldsJson) {
  const form = await load();
  const fields = JSON.parse(fieldsJson);
  const wanted = new Map(Object.entries(fields).map(([k, v]) => [norm(k), v]));
  const doc = new HwpDocument(form.slice());
  try {
    const { control, cellCount } = findTable(doc);
    for (let cell = 0; cell + 1 < cellCount; cell++) {
      const key = norm(cellText(doc, control, cell));
      const value = wanted.get(key);
      if (value == null || value === '') continue;
      if (cellText(doc, control, cell + 1).trim() !== '') continue;
      writeCell(doc, control, cell + 1, value);
      wanted.delete(key);
    }
    return doc.exportHwp();
  } finally {
    doc.free();
  }
}
