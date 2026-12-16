import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { afterAll, beforeAll, beforeEach, describe, it } from 'vitest';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  type RulesTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  Bytes,
  collection,
  collectionGroup,
  doc,
  getDoc,
  getDocs,
  runTransaction,
  setDoc,
  updateDoc,
  writeBatch,
  type Firestore,
} from 'firebase/firestore';

let env: RulesTestEnvironment;

beforeAll(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-meetdocs',
    firestore: {
      rules: readFileSync(resolve(__dirname, '../firestore.rules'), 'utf8'),
      host: '127.0.0.1',
      port: 8080,
    },
  });
});

afterAll(async () => {
  await env.cleanup();
});

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'config/team'), { emails: ['member@example.com'] });
    await setDoc(doc(db, 'meetings/m1'), { title: 't' });
    await setDoc(doc(db, 'meetings/m1/agendaItems/a1'), { agenda: 'x' });
    await setDoc(doc(db, 'templates/t1'), { name: 'n' });
  });
});

const member = () =>
  env.authenticatedContext('u1', { email: 'member@example.com', email_verified: true }).firestore();
const memberUpper = () =>
  env.authenticatedContext('u2', { email: 'Member@Example.com', email_verified: true }).firestore();
const outsider = () =>
  env.authenticatedContext('u3', { email: 'other@example.com' }).firestore();
const anon = () => env.unauthenticatedContext().firestore();

describe('firestore rules', () => {
  it('비로그인 사용자는 meetings 읽기 거부', async () => {
    await assertFails(getDoc(doc(anon(), 'meetings/m1')));
  });

  it('비팀원은 meetings, templates 읽기·쓰기 거부', async () => {
    const db = outsider();
    await assertFails(getDoc(doc(db, 'meetings/m1')));
    await assertFails(setDoc(doc(db, 'meetings/m2'), { title: 'x' }));
    await assertFails(getDoc(doc(db, 'templates/t1')));
    await assertFails(setDoc(doc(db, 'templates/t2'), { name: 'x' }));
  });

  it('팀원은 meetings, agendaItems, templates 읽기·쓰기 허용', async () => {
    const db = member();
    await assertSucceeds(getDoc(doc(db, 'meetings/m1')));
    await assertSucceeds(setDoc(doc(db, 'meetings/m2'), { title: 'x' }));
    await assertSucceeds(getDoc(doc(db, 'meetings/m1/agendaItems/a1')));
    await assertSucceeds(
      setDoc(doc(db, 'meetings/m1/agendaItems/a2'), { agenda: 'y' }),
    );
    await assertSucceeds(getDoc(doc(db, 'templates/t1')));
    await assertSucceeds(setDoc(doc(db, 'templates/t2'), { name: 'x' }));
  });

  it('토큰 이메일이 Member@Example.com이어도 허용', async () => {
    await assertSucceeds(getDoc(doc(memberUpper(), 'meetings/m1')));
  });

  it('팀원도 config/team 쓰기 거부, 읽기는 허용', async () => {
    const db = member();
    await assertSucceeds(getDoc(doc(db, 'config/team')));
    await assertFails(setDoc(doc(db, 'config/team'), { emails: [] }));
  });

  it('비팀원은 config/team 읽기 거부', async () => {
    await assertFails(getDoc(doc(outsider(), 'config/team')));
  });

  it('collectionGroup agendaItems 쿼리는 아무도 못 한다(게스트 데이터 섞임 방지)', async () => {
    await assertFails(getDocs(collectionGroup(member(), 'agendaItems')));
    await assertFails(getDocs(collectionGroup(outsider(), 'agendaItems')));
  });
});

// 클라이언트(usageDayKey)와 같은 KST 기준 날짜 번호.
const todayKey = () =>
  String(Math.floor((Date.now() + 9 * 3600 * 1000) / 86400000));

/// 앱이 하는 것과 같이: 사용량 +1과 회의 생성을 한 트랜잭션으로.
/// 회의 ID는 "날짜번호-몇번째"(보안 규칙이 이 형식을 요구한다).
async function guestCreate(db: Firestore, uid: string): Promise<string> {
  const usage = doc(db, `users/${uid}/usage/${todayKey()}`);
  let id = '';
  await runTransaction(db, async (tx) => {
    const snap = await tx.get(usage);
    const used = snap.exists() ? (snap.data().count as number) : 0;
    id = `${todayKey()}-${used + 1}`;
    tx.set(usage, { count: used + 1 });
    tx.set(doc(db, `users/${uid}/meetings/${id}`), { title: 't' });
  });
  return id;
}

const first = () => `${todayKey()}-1`;

describe('게스트(팀원 아님) 공간', () => {
  it('자기 공간의 회의·안건·템플릿은 읽고 쓸 수 있다', async () => {
    const db = outsider();
    await assertSucceeds(guestCreate(db, 'u3'));
    await assertSucceeds(getDoc(doc(db, `users/u3/meetings/${first()}`)));
    await assertSucceeds(
      setDoc(doc(db, `users/u3/meetings/${first()}/agendaItems/a`), { agenda: 'x' }),
    );
    await assertSucceeds(
      getDocs(collection(db, `users/u3/meetings/${first()}/agendaItems`)),
    );
    await assertSucceeds(setDoc(doc(db, 'users/u3/templates/t'), { name: 'n' }));
    await assertSucceeds(getDocs(collection(db, 'users/u3/templates')));
  });

  it('사용량을 올리지 않고 회의를 만들 수는 없다', async () => {
    await assertFails(
      setDoc(doc(outsider(), `users/u3/meetings/${first()}`), { title: 't' }),
    );
  });

  it('하루 3건까지만 만들 수 있다', async () => {
    const db = outsider();
    await assertSucceeds(guestCreate(db, 'u3'));
    await assertSucceeds(guestCreate(db, 'u3'));
    await assertSucceeds(guestCreate(db, 'u3'));
    await assertFails(guestCreate(db, 'u3'));
  });

  it('사용량은 1씩만 올릴 수 있고 되돌릴 수 없다', async () => {
    const db = outsider();
    const usage = doc(db, `users/u3/usage/${todayKey()}`);
    await assertFails(setDoc(usage, { count: 0 }));
    await assertSucceeds(setDoc(usage, { count: 1 }));
    await assertFails(setDoc(usage, { count: 3 }));
    await assertFails(setDoc(usage, { count: 1 }));
  });

  it('다른 사람 공간은 읽을 수도 쓸 수도 없다(팀원 포함)', async () => {
    await assertSucceeds(guestCreate(outsider(), 'u3'));
    const stranger = env
      .authenticatedContext('u9', { email: 'x@example.com' })
      .firestore();
    await assertFails(getDoc(doc(stranger, `users/u3/meetings/${first()}`)));
    await assertFails(getDoc(doc(member(), `users/u3/meetings/${first()}`)));
    await assertFails(
      setDoc(doc(stranger, 'users/u3/meetings/g9'), { title: 'x' }),
    );
  });

  it('용어집: 팀원은 팀 용어집, 게스트는 자기 용어집만', async () => {
    await assertSucceeds(
      setDoc(doc(member(), 'settings/glossary'), { terms: ['MeetDocs'] }),
    );
    await assertSucceeds(getDoc(doc(member(), 'settings/glossary')));
    await assertFails(getDoc(doc(outsider(), 'settings/glossary')));
    await assertFails(
      setDoc(doc(outsider(), 'settings/glossary'), { terms: ['x'] }),
    );
    await assertSucceeds(
      setDoc(doc(outsider(), 'users/u3/settings/glossary'), { terms: ['x'] }),
    );
    await assertFails(getDoc(doc(member(), 'users/u3/settings/glossary')));
  });

  it('이메일 인증이 안 된 계정은 팀원 주소여도 팀 데이터를 못 본다', async () => {
    const unverified = env
      .authenticatedContext('u8', { email: 'member@example.com', email_verified: false })
      .firestore();
    await assertFails(getDoc(doc(unverified, 'meetings/m1')));
    await assertFails(getDoc(doc(unverified, 'config/team')));
  });

  it('게스트는 팀 회의를 볼 수 없다', async () => {
    await assertFails(getDocs(collection(outsider(), 'meetings')));
  });

  it('한 번에 묶어 보내도 사용량 1로 회의 2개를 만들 수 없다', async () => {
    const db = outsider();
    const usage = doc(db, `users/u3/usage/${todayKey()}`);
    const batch = writeBatch(db);
    batch.set(usage, { count: 1 });
    batch.set(doc(db, `users/u3/meetings/${todayKey()}-1`), { title: 'a' });
    batch.set(doc(db, `users/u3/meetings/${todayKey()}-2`), { title: 'b' });
    await assertFails(batch.commit());
  });

  it('회의 ID가 "날짜번호-몇번째" 형식이 아니면 만들 수 없다', async () => {
    const db = outsider();
    const usage = doc(db, `users/u3/usage/${todayKey()}`);
    const batch = writeBatch(db);
    batch.set(usage, { count: 1 });
    batch.set(doc(db, 'users/u3/meetings/random-id'), { title: 'a' });
    await assertFails(batch.commit());
  });

  it('게스트 템플릿은 정해진 항목과 크기만 저장된다', async () => {
    const db = outsider();
    const t = (data: object) => setDoc(doc(db, 'users/u3/templates/t'), data);
    const ok = { name: 'n', description: null, agendaItems: ['a'], participants: ['p'] };
    await assertSucceeds(t(ok));
    await assertFails(t({ ...ok, name: 'x'.repeat(101) }));
    await assertFails(t({ ...ok, agendaItems: Array(31).fill('a') }));
    await assertFails(t({ ...ok, junk: 'x'.repeat(1000) }));
    await assertSucceeds(t({ ...ok, markdown: '## a\n## b' }));
    await assertFails(t({ ...ok, markdown: 'x'.repeat(5001) }));
    const hwp = { ...ok, agendaItems: [], hwpFields: { '일시': 'date' } };
    await assertSucceeds(t({ ...hwp, hwpForm: Bytes.fromUint8Array(new Uint8Array(300 * 1024)) }));
    await assertFails(t({ ...hwp, hwpForm: Bytes.fromUint8Array(new Uint8Array(300 * 1024 + 1)) }));
    await assertFails(t({ ...hwp, hwpForm: 'not-bytes' }));
    await assertSucceeds(t({ ...hwp, place: '3층', host: '홍길동', recorder: '김철수' }));
    await assertFails(t({ ...hwp, place: 'x'.repeat(201) }));
  });

  it('게스트 용어집은 glossary 한 문서, 200개까지', async () => {
    const db = outsider();
    await assertSucceeds(
      setDoc(doc(db, 'users/u3/settings/glossary'), { terms: Array(200).fill('t') }),
    );
    await assertFails(
      setDoc(doc(db, 'users/u3/settings/glossary'), { terms: Array(201).fill('t') }),
    );
    await assertFails(setDoc(doc(db, 'users/u3/settings/other'), { terms: [] }));
  });

  it('게스트 회의 원문과 안건 크기 제한', async () => {
    const db = outsider();
    const id = await guestCreate(db, 'u3');
    const m = doc(db, `users/u3/meetings/${id}`);
    await assertSucceeds(updateDoc(m, { rawText: 'x'.repeat(1000) }));
    await assertFails(updateDoc(m, { rawText: 'x'.repeat(400001) }));
    await assertFails(updateDoc(m, { title: 'x'.repeat(201) }));
    await assertSucceeds(updateDoc(m, { place: '3층', host: '홍길동', recorder: '김철수' }));
    await assertFails(updateDoc(m, { place: 'x'.repeat(201) }));
    await assertSucceeds(updateDoc(m, { hwpExtra: { '비고': '메모' } }));
    const many = Object.fromEntries(Array.from({ length: 61 }, (_, i) => [`k${i}`, 'v']));
    await assertFails(updateDoc(m, { hwpExtra: many }));
    const preview = Array(20).fill({ agenda: '예산', content: '요약' });
    await assertSucceeds(updateDoc(m, { previewItems: preview, previewDrafting: '일정' }));
    await assertFails(updateDoc(m, { previewItems: [...preview, { agenda: 'x' }] }));
    await assertFails(updateDoc(m, { previewDrafting: 'x'.repeat(301) }));
    const a = doc(db, `users/u3/meetings/${id}/agendaItems/a`);
    await assertSucceeds(setDoc(a, { agenda: '예산', content: '내용' }));
    await assertFails(setDoc(a, { agenda: 'x'.repeat(301) }));
    await assertFails(setDoc(a, { content: 'x'.repeat(50001) }));
  });
});
