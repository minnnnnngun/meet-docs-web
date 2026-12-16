// HWP 회의록 양식의 표 칸을 채워 HWP 파일 바이트로 돌려준다.
// 기본 양식은 버서커 회의록(berserker-form.hwp), 사용자가 올린 양식도 쓸 수 있다.
// 엔진은 rhwp(@rhwp/core, MIT, RHWP-LICENSE.txt)다. 용량이 커서 HWP를 다룰 때만 불러온다.
import init, { HwpDocument } from './rhwp.js';

let engine = null;
let defaultForm = null;

function loadEngine() {
  engine ??= init({
    module_or_path: new URL('./rhwp_bg.wasm', import.meta.url),
  }).catch((e) => {
    engine = null; // 다음 번에 다시 시도한다.
    throw e;
  });
  return engine;
}

function loadDefaultForm() {
  defaultForm ??= (async () => {
    const res = await fetch(new URL('./berserker-form.hwp', import.meta.url));
    if (!res.ok) throw new Error(`양식 파일을 불러오지 못했습니다 (${res.status})`);
    return new Uint8Array(await res.arrayBuffer());
  })().catch((e) => {
    defaultForm = null;
    throw e;
  });
  return defaultForm;
}

function open(bytes) {
  try {
    return new HwpDocument(bytes.slice());
  } catch (e) {
    throw new Error('HWP 파일을 읽지 못했습니다. 한글(.hwp) 파일인지 확인해 주세요.');
  }
}

const norm = (s) => String(s ?? '').replace(/\s+/g, '');

// 첫 구역에서 가장 칸이 많은 표를 찾는다(제목 줄 뒤에 표가 있어도 된다).
function findTable(doc) {
  let best = null;
  const paras = Math.min(doc.getParagraphCount(0), 50);
  for (let para = 0; para < paras; para++) {
    for (let control = 0; control < 16; control++) {
      try {
        const dims = JSON.parse(doc.getTableDimensions(0, para, control));
        if (!best || dims.cellCount > best.cellCount) {
          best = {
            para,
            control,
            cellCount: dims.cellCount,
            colCount: dims.colCount,
          };
        }
      } catch (_) {
        // 표가 아닌 컨트롤(구역·단 정의 등)이거나 컨트롤이 더 없다.
      }
    }
  }
  if (!best) {
    throw new Error('양식에서 표를 찾지 못했습니다. 표가 있는 HWP 양식을 올려 주세요.');
  }
  return best;
}

function cellText(doc, t, cell) {
  const count = doc.getCellParagraphCount(0, t.para, t.control, cell);
  let text = '';
  for (let p = 0; p < count; p++) {
    text += doc.getTextInCell(0, t.para, t.control, cell, p, 0, 9999);
  }
  return text;
}

function writeCell(doc, t, cell, text) {
  const lines = String(text).split('\n');
  let para = 0;
  lines.forEach((line, i) => {
    if (i > 0) {
      const end = doc.getCellParagraphLength(0, t.para, t.control, cell, para);
      doc.splitParagraphInCell(0, t.para, t.control, cell, para, end);
      para++;
    }
    if (line) doc.insertTextInCell(0, t.para, t.control, cell, para, 0, line);
  });
}

// 표 맨 윗줄을 가로로 꽉 채운 제목 칸(글이 있는 것). 없으면 -1.
function titleCell(doc, t) {
  for (let cell = 0; cell < t.cellCount; cell++) {
    const info = JSON.parse(doc.getCellInfo(0, t.para, t.control, cell));
    if (info.row > 0) break;
    if (info.colSpan >= t.colCount && cellText(doc, t, cell).trim() !== '') {
      return cell;
    }
  }
  return -1;
}

// 제목 칸의 글을 바꾼다. 첫 문단의 글자 서식(글꼴·크기)을 그대로 쓴다.
function replaceCellText(doc, t, cell, text) {
  const count = doc.getCellParagraphCount(0, t.para, t.control, cell);
  for (let p = count - 1; p >= 0; p--) {
    const len = doc.getCellParagraphLength(0, t.para, t.control, cell, p);
    if (len > 0) doc.deleteTextInCell(0, t.para, t.control, cell, p, 0, len);
  }
  doc.insertTextInCell(0, t.para, t.control, cell, 0, 0, text);
}

// 이름 칸(글이 있고 바로 오른쪽 칸이 비어 있는 칸)의 이름 목록을 JSON 배열로.
// 맨 위 제목 칸은 이름 칸이 아니다.
// 회의록을 열 때 엔진과 기본 양식을 미리 받아 두어 HWP 다운로드를 바로 하게 한다.
export async function warmUp() {
  await Promise.all([loadEngine(), loadDefaultForm()]);
}

export async function scanHwp(bytes) {
  await loadEngine();
  const doc = open(bytes);
  try {
    const t = findTable(doc);
    const title = titleCell(doc, t);
    const labels = [];
    for (let cell = 0; cell + 1 < t.cellCount; cell++) {
      if (cell === title) continue;
      const label = cellText(doc, t, cell).replace(/\s+/g, ' ').trim();
      if (!label || cellText(doc, t, cell + 1).trim() !== '') continue;
      if (!labels.some((l) => norm(l) === norm(label))) labels.push(label);
    }
    return JSON.stringify(labels);
  } finally {
    doc.free();
  }
}

// fields: {"일시": "...", "참석자": "...", ...} — 키는 양식 왼쪽 칸 이름(공백 무시).
// 이름 칸 바로 오른쪽 칸에 값을 쓴다. form을 주지 않으면 기본(버서커) 양식.
// title을 주면 표 맨 위 제목 칸의 글을 그것으로 바꾼다.
export async function fillHwp(fieldsJson, form, title) {
  await loadEngine();
  const bytes = form ?? (await loadDefaultForm());
  const fields = JSON.parse(fieldsJson);
  const wanted = new Map(Object.entries(fields).map(([k, v]) => [norm(k), v]));
  const doc = open(bytes);
  try {
    const t = findTable(doc);
    const titleIdx = titleCell(doc, t);
    for (let cell = 0; cell + 1 < t.cellCount; cell++) {
      if (cell === titleIdx) continue;
      const key = norm(cellText(doc, t, cell));
      const value = wanted.get(key);
      if (value == null || value === '') continue;
      if (cellText(doc, t, cell + 1).trim() !== '') continue;
      writeCell(doc, t, cell + 1, value);
      wanted.delete(key);
    }
    if (title && titleIdx >= 0) replaceCellText(doc, t, titleIdx, title);
    return doc.exportHwp();
  } finally {
    doc.free();
  }
}
