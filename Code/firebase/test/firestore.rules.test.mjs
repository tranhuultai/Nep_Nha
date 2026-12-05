// Story 9.2 · TC05: luật Firestore trên Emulator, ba đường dẫn × ba vai.
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import { deleteDoc, doc, getDoc, setDoc } from 'firebase/firestore';

const OWNER = 'chu-tai-khoan';
const OTHER = 'nguoi-khac';

const PATHS = [
  ['users/{uid}', `users/${OWNER}`],
  ['users/{uid}/backups/{backupId}', `users/${OWNER}/backups/1733380000000000`],
  ['users/{uid}/backups/{backupId}/chunks/{i}', `users/${OWNER}/backups/1733380000000000/chunks/0`],
];

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-nepnha',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});

after(() => env.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    for (const [, path] of PATHS) await setDoc(doc(ctx.firestore(), path), { co: true });
  });
});

for (const [name, path] of PATHS) {
  describe(name, () => {
    test('chủ tài khoản đọc, ghi, xóa được', async () => {
      const db = env.authenticatedContext(OWNER).firestore();
      await assertSucceeds(getDoc(doc(db, path)));
      await assertSucceeds(setDoc(doc(db, path), { moi: 1 }));
      await assertSucceeds(deleteDoc(doc(db, path)));
    });

    test('tài khoản khác bị từ chối', async () => {
      const db = env.authenticatedContext(OTHER).firestore();
      await assertFails(getDoc(doc(db, path)));
      await assertFails(setDoc(doc(db, path), { moi: 1 }));
      await assertFails(deleteDoc(doc(db, path)));
    });

    test('chưa đăng nhập bị từ chối', async () => {
      const db = env.unauthenticatedContext().firestore();
      await assertFails(getDoc(doc(db, path)));
      await assertFails(setDoc(doc(db, path), { moi: 1 }));
      await assertFails(deleteDoc(doc(db, path)));
    });
  });
}

test('đường dẫn ngoài users/{uid} bị từ chối kể cả khi đã đăng nhập', async () => {
  const db = env.authenticatedContext(OWNER).firestore();
  await assertFails(getDoc(doc(db, 'public/x')));
  await assertFails(setDoc(doc(db, 'public/x'), { a: 1 }));
});
