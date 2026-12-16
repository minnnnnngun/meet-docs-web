// v6 (2026-12-16): 더 많은 양식을 읽는다.
//   - 문서의 모든 표를 본다(가장 큰 표 하나만 보지 않는다).
//   - 이름 칸 오른쪽이 비어 있으면 거기에, 아니면 바로 아래 칸이 비어 있으면 거기에 채운다.
//   - 양식 어디든(표 안·밖) {{일시}}처럼 적은 자리 표시를 그 칸 이름으로 보고 그 자리에 채운다.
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

// 이만큼까지의 문단만 살펴본다(아주 긴 문서에서 느려지지 않게).
const MAX_PARAS = 400;

// {{이름}} 자리 표시.
const PLACEHOLDER = /\{\{\s*([^{}]+?)\s*\}\}/g;
const hasPlaceholder = (text) => /\{\{[^{}]+\}\}/.test(text);

// 문서의 모든 표: {sec, para, control, cellCount, colCount}.
function* tablesIn(doc) {
  const secs = doc.getSectionCount();
  for (let sec = 0; sec < secs; sec++) {
    const paras = Math.min(doc.getParagraphCount(sec), MAX_PARAS);
    for (let para = 0; para < paras; para++) {
      for (let control = 0; control < 16; control++) {
        let dims;
        try {
          dims = JSON.parse(doc.getTableDimensions(sec, para, control));
        } catch (_) {
          continue; // 표가 아닌 컨트롤이거나 컨트롤이 더 없다.
        }
        yield {
          sec,
          para,
          control,
          cellCount: dims.cellCount,
          colCount: dims.colCount,
        };
      }
    }
  }
}

function cellText(doc, t, cell) {
  const count = doc.getCellParagraphCount(t.sec, t.para, t.control, cell);
  let text = '';
  for (let p = 0; p < count; p++) {
    text += doc.getTextInCell(t.sec, t.para, t.control, cell, p, 0, 9999);
  }
  return text;
}

// 칸 [cell]의 [para]번째 문단 [offset] 자리에 여러 줄 글을 넣는다(줄마다 문단을 나눈다).
function insertLinesInCell(doc, t, cell, para, offset, text) {
  let p = para;
  let off = offset;
  String(text)
    .split('\n')
    .forEach((line, i) => {
      if (i > 0) {
        doc.splitParagraphInCell(t.sec, t.para, t.control, cell, p, off);
        p++;
        off = 0;
      }
      if (line) {
        doc.insertTextInCell(t.sec, t.para, t.control, cell, p, off, line);
        off += line.length;
      }
    });
}

// 본문 [sec]·[para] 문단 [offset] 자리에 여러 줄 글을 넣는다.
function insertLinesInBody(doc, sec, para, offset, text) {
  let p = para;
  let off = offset;
  String(text)
    .split('\n')
    .forEach((line, i) => {
      if (i > 0) {
        doc.splitParagraph(sec, p, off);
        p++;
        off = 0;
      }
      if (line) {
        doc.insertText(sec, p, off, line);
        off += line.length;
      }
    });
}

function writeCell(doc, t, cell, text) {
  insertLinesInCell(doc, t, cell, 0, 0, text);
}

// 제목 칸의 글을 바꾼다. 첫 문단의 글자 서식(글꼴·크기)을 그대로 쓴다.
function replaceCellText(doc, t, cell, text) {
  const count = doc.getCellParagraphCount(t.sec, t.para, t.control, cell);
  for (let p = count - 1; p >= 0; p--) {
    const len = doc.getCellParagraphLength(t.sec, t.para, t.control, cell, p);
    if (len > 0) doc.deleteTextInCell(t.sec, t.para, t.control, cell, p, 0, len);
  }
  doc.insertTextInCell(t.sec, t.para, t.control, cell, 0, 0, text);
}

// 표의 이름 칸과 채울 칸 짝, 그리고 맨 위 제목 칸.
// - 이름 칸: 글이 있는(30자 이하, 자리 표시 아님) 칸. 오른쪽 칸이 비었으면 거기,
//   아니면 바로 아래 칸이 비었으면 거기에 채운다. 한 칸은 한 번만 채운다.
// - 제목 칸: 첫 표 맨 윗줄을 가로로 꽉 채운 글 있는 칸(바로 아래가 빈칸이면 이름 칸으로 본다).
function fieldSlots(doc) {
  const slots = [];
  let title = null;
  let first = true;
  for (const t of tablesIn(doc)) {
    const cells = [];
    for (let i = 0; i < t.cellCount; i++) {
      const info = JSON.parse(doc.getCellInfo(t.sec, t.para, t.control, i));
      cells.push({ ...info, i, text: cellText(doc, t, i) });
    }
    const at = new Map(cells.map((c) => [`${c.row},${c.col}`, c]));
    const empty = (c) => c != null && c.text.trim() === '';
    let titleIdx = -1;
    if (first) {
      first = false;
      const top = cells.find(
        (c) => c.row === 0 && c.colSpan >= t.colCount && c.text.trim() !== '',
      );
      if (top && !empty(at.get(`${top.rowSpan},${top.col}`))) {
        titleIdx = top.i;
        title = { t, cell: top.i };
      }
    }
    const used = new Set();
    for (const c of cells) {
      if (c.i === titleIdx || used.has(c.i)) continue;
      const label = c.text.replace(/\s+/g, ' ').trim();
      if (!label || label.length > 30 || hasPlaceholder(label)) continue;
      const right = at.get(`${c.row},${c.col + c.colSpan}`);
      const below = at.get(`${c.row + c.rowSpan},${c.col}`);
      const target = [right, below].find((x) => empty(x) && !used.has(x.i));
      if (!target) continue;
      used.add(target.i);
      slots.push({ t, label, target: target.i });
    }
  }
  return { slots, title };
}

// 문서의 {{이름}} 자리 표시 위치(본문·표 안).
function placeholders(doc) {
  const out = [];
  const secs = doc.getSectionCount();
  for (let sec = 0; sec < secs; sec++) {
    const paras = Math.min(doc.getParagraphCount(sec), MAX_PARAS);
    for (let para = 0; para < paras; para++) {
      const len = doc.getParagraphLength(sec, para);
      if (!len) continue;
      const text = doc.getTextRange(sec, para, 0, len);
      for (const m of text.matchAll(PLACEHOLDER)) {
        out.push({ sec, para, offset: m.index, length: m[0].length, name: m[1] });
      }
    }
  }
  for (const t of tablesIn(doc)) {
    for (let cell = 0; cell < t.cellCount; cell++) {
      const count = doc.getCellParagraphCount(t.sec, t.para, t.control, cell);
      for (let cp = 0; cp < count; cp++) {
        const text = doc.getTextInCell(t.sec, t.para, t.control, cell, cp, 0, 9999);
        for (const m of text.matchAll(PLACEHOLDER)) {
          out.push({ t, cell, cp, offset: m.index, length: m[0].length, name: m[1] });
        }
      }
    }
  }
  return out;
}

// 자리 표시를 값으로 바꾼다(값이 없으면 지운다). 뒤에서부터 바꿔 앞 위치가 밀리지 않게 한다.
function fillPlaceholders(doc, wanted) {
  const all = placeholders(doc);
  const inCells = all
    .filter((p) => p.t)
    .sort(
      (a, b) =>
        b.cell - a.cell || b.cp - a.cp || b.offset - a.offset,
    );
  for (const p of inCells) {
    const value = wanted.get(norm(p.name)) ?? '';
    doc.deleteTextInCell(p.t.sec, p.t.para, p.t.control, p.cell, p.cp, p.offset, p.length);
    insertLinesInCell(doc, p.t, p.cell, p.cp, p.offset, value);
  }
  const inBody = all
    .filter((p) => !p.t)
    .sort((a, b) => b.sec - a.sec || b.para - a.para || b.offset - a.offset);
  for (const p of inBody) {
    const value = wanted.get(norm(p.name)) ?? '';
    doc.deleteText(p.sec, p.para, p.offset, p.length);
    insertLinesInBody(doc, p.sec, p.para, p.offset, value);
  }
}

// 회의록을 열 때 엔진과 기본 양식을 미리 받아 두어 HWP 다운로드를 바로 하게 한다.
export async function warmUp() {
  await Promise.all([loadEngine(), loadDefaultForm()]);
}

// 채울 칸 이름 목록(JSON 배열): 표의 이름 칸과 {{이름}} 자리 표시.
export async function scanHwp(bytes) {
  await loadEngine();
  const doc = open(bytes);
  try {
    const labels = [];
    const add = (label) => {
      if (!labels.some((l) => norm(l) === norm(label))) labels.push(label);
    };
    for (const s of fieldSlots(doc).slots) add(s.label);
    for (const p of placeholders(doc)) add(p.name);
    return JSON.stringify(labels);
  } finally {
    doc.free();
  }
}

// fields: {"일시": "...", "참석자": "...", ...} — 키는 칸 이름이나 자리 표시 이름(공백 무시).
// form을 주지 않으면 기본(버서커) 양식. title을 주면 첫 표 맨 위 제목 칸의 글을 그것으로 바꾼다.
export async function fillHwp(fieldsJson, form, title) {
  await loadEngine();
  const bytes = form ?? (await loadDefaultForm());
  const fields = JSON.parse(fieldsJson);
  const wanted = new Map(Object.entries(fields).map(([k, v]) => [norm(k), v]));
  const doc = open(bytes);
  try {
    const { slots, title: titleCell } = fieldSlots(doc);
    for (const s of slots) {
      const value = wanted.get(norm(s.label));
      if (value == null || value === '') continue;
      writeCell(doc, s.t, s.target, value);
    }
    if (title && titleCell) replaceCellText(doc, titleCell.t, titleCell.cell, title);
    fillPlaceholders(doc, wanted);
    return doc.exportHwp();
  } finally {
    doc.free();
  }
}
