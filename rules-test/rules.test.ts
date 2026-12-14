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
  collection,
  collectionGroup,
  doc,
  getDoc,
  getDocs,
  runTransaction,
  setDoc,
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
async function guestCreate(db: Firestore, uid: string, meetingId: string) {
  const usage = doc(db, `users/${uid}/usage/${todayKey()}`);
  await runTransaction(db, async (tx) => {
    const snap = await tx.get(usage);
    const used = snap.exists() ? (snap.data().count as number) : 0;
    tx.set(usage, { count: used + 1 });
    tx.set(doc(db, `users/${uid}/meetings/${meetingId}`), { title: 't' });
  });
}

describe('게스트(팀원 아님) 공간', () => {
  it('자기 공간의 회의·안건·템플릿은 읽고 쓸 수 있다', async () => {
    const db = outsider();
    await assertSucceeds(guestCreate(db, 'u3', 'g1'));
    await assertSucceeds(getDoc(doc(db, 'users/u3/meetings/g1')));
    await assertSucceeds(
      setDoc(doc(db, 'users/u3/meetings/g1/agendaItems/a'), { agenda: 'x' }),
    );
    await assertSucceeds(
      getDocs(collection(db, 'users/u3/meetings/g1/agendaItems')),
    );
    await assertSucceeds(setDoc(doc(db, 'users/u3/templates/t'), { name: 'n' }));
    await assertSucceeds(getDocs(collection(db, 'users/u3/templates')));
  });

  it('사용량을 올리지 않고 회의를 만들 수는 없다', async () => {
    await assertFails(
      setDoc(doc(outsider(), 'users/u3/meetings/g1'), { title: 't' }),
    );
  });

  it('하루 3건까지만 만들 수 있다', async () => {
    const db = outsider();
    await assertSucceeds(guestCreate(db, 'u3', 'g1'));
    await assertSucceeds(guestCreate(db, 'u3', 'g2'));
    await assertSucceeds(guestCreate(db, 'u3', 'g3'));
    await assertFails(guestCreate(db, 'u3', 'g4'));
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
    await assertSucceeds(guestCreate(outsider(), 'u3', 'g1'));
    const stranger = env
      .authenticatedContext('u9', { email: 'x@example.com' })
      .firestore();
    await assertFails(getDoc(doc(stranger, 'users/u3/meetings/g1')));
    await assertFails(getDoc(doc(member(), 'users/u3/meetings/g1')));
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
});
