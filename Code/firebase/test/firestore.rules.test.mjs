// Story 9.2 · TC05: luật Firestore trên Emulator (ADR-004, ADR-012), bản siết chặt.
//
// Hợp đồng luật:
// - Chỉ 3 đường dẫn: users/{uid}; users/{uid}/backups/{s0|s1|s2};
//   users/{uid}/backups/{s0|s1|s2}/chunks/{0..11}. Không match đệ quy.
// - Đọc, xóa: chủ tài khoản, KHÔNG cần email_verified.
// - Tạo, cập nhật: chủ + token.email_verified == true, đúng schema.
// - Gọi SDK `firebase/firestore` trực tiếp (không qua BackupService) cũng không vượt được luật.
// - (19) Không có bộ đếm (counter) nào trong luật hay dữ liệu để client sửa; hạn mức
//   chỉ do allowlist ID (3 slot × 12 chunk) quyết định.
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  Bytes,
  Timestamp,
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  setDoc,
  updateDoc,
} from 'firebase/firestore';

const OWNER = 'chu-tai-khoan';
const OTHER = 'nguoi-khac';
const LEGACY_ID = '1733380000000000';
const MAX_CHUNK = 900 * 1024 - 1; // 921599

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-nepnha',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});

after(() => env.cleanup());

beforeEach(() => env.clearFirestore());

// --- Ngữ cảnh -------------------------------------------------------------
const verified = () => env.authenticatedContext(OWNER, { email_verified: true }).firestore();
const unverified = () => env.authenticatedContext(OWNER, { email_verified: false }).firestore();
const noClaim = () => env.authenticatedContext(OWNER).firestore();
const other = () => env.authenticatedContext(OTHER, { email_verified: true }).firestore();
const anon = () => env.unauthenticatedContext().firestore();

// --- Dữ liệu mẫu ----------------------------------------------------------
const userDoc = (extra = {}) => ({
  displayName: 'Trần Văn An',
  createdAt: Timestamp.now(),
  pending: ['s0'],
  ...extra,
});
const manifest = (extra = {}) => ({
  createdAt: '2026-12-06T10:00:00.000Z',
  appVersion: '1.0.0',
  schemaVersion: 1,
  chunkCount: 2,
  sizeBytes: 1000,
  sha256: 'a'.repeat(64),
  ...extra,
});
const chunk = (n = 16) => ({ data: Bytes.fromUint8Array(new Uint8Array(n)) });

const uPath = `users/${OWNER}`;
const bPath = (id) => `users/${OWNER}/backups/${id}`;
const cPath = (id, i) => `users/${OWNER}/backups/${id}/chunks/${i}`;

/** Gieo dữ liệu bỏ qua luật. */
const seed = (entries) =>
  env.withSecurityRulesDisabled(async (ctx) => {
    for (const [path, data] of entries) await setDoc(doc(ctx.firestore(), path), data);
  });

const seedBackup = (id, chunks = 2) =>
  seed([
    [uPath, { displayName: 'An', pending: [] }],
    [bPath(id), manifest({ chunkCount: chunks })],
    ...Array.from({ length: chunks }, (_, i) => [cPath(id, i), chunk(8)]),
  ]);

// --- TC05: ba đường dẫn × ba vai ------------------------------------------
const PATHS = [
  ['users/{uid}', uPath, () => userDoc()],
  ['users/{uid}/backups/{backupId}', bPath('s0'), () => manifest()],
  ['users/{uid}/backups/{backupId}/chunks/{i}', cPath('s0', 0), () => chunk()],
];

for (const [name, path, make] of PATHS) {
  describe(`TC05 ${name}`, () => {
    beforeEach(() => seed([[path, make()]]));

    test('chủ đã xác minh đọc, tạo/cập nhật, xóa được', async () => {
      const db = verified();
      await assertSucceeds(getDoc(doc(db, path)));
      await assertSucceeds(setDoc(doc(db, path), make()));
      await assertSucceeds(deleteDoc(doc(db, path)));
    });

    test('tài khoản khác đọc, ghi, xóa đều bị từ chối', async () => {
      const db = other();
      await assertFails(getDoc(doc(db, path)));
      await assertFails(setDoc(doc(db, path), make()));
      await assertFails(updateDoc(doc(db, path), { x: 1 }));
      await assertFails(deleteDoc(doc(db, path)));
    });

    test('chưa đăng nhập đọc, ghi, xóa đều bị từ chối', async () => {
      const db = anon();
      await assertFails(getDoc(doc(db, path)));
      await assertFails(setDoc(doc(db, path), make()));
      await assertFails(deleteDoc(doc(db, path)));
    });
  });
}

test('đường dẫn ngoài users/{uid} bị từ chối kể cả khi đã đăng nhập', async () => {
  const db = verified();
  await assertFails(getDoc(doc(db, 'public/x')));
  await assertFails(setDoc(doc(db, 'public/x'), { a: 1 }));
});

// --- (1)(2) chủ đã xác minh tạo + cập nhật --------------------------------
describe('chủ đã xác minh', () => {
  test('(1) tạo users, manifest, chunk hợp lệ', async () => {
    const db = verified();
    await assertSucceeds(setDoc(doc(db, uPath), userDoc()));
    await assertSucceeds(setDoc(doc(db, cPath('s0', 0)), chunk()));
    await assertSucceeds(setDoc(doc(db, cPath('s0', 1)), chunk()));
    await assertSucceeds(setDoc(doc(db, bPath('s0')), manifest()));
  });

  test('(1) users chỉ có displayName cũng hợp lệ (pending, createdAt không bắt buộc)', async () => {
    await assertSucceeds(setDoc(doc(verified(), uPath), { displayName: 'An' }));
  });

  test('(2) cập nhật users, manifest, chunk đã có', async () => {
    await seedBackup('s0');
    const db = verified();
    await assertSucceeds(setDoc(doc(db, uPath), userDoc({ pending: [] })));
    await assertSucceeds(updateDoc(doc(db, uPath), { displayName: 'Tên mới' }));
    await assertSucceeds(setDoc(doc(db, bPath('s0')), manifest({ sizeBytes: 2000 })));
    await assertSucceeds(setDoc(doc(db, cPath('s0', 0)), chunk(32)));
  });

  test('(1) users: displayName > 120 ký tự hoặc pending > 5 phần tử bị từ chối', async () => {
    const db = verified();
    await assertFails(setDoc(doc(db, uPath), userDoc({ displayName: 'a'.repeat(121) })));
    await assertSucceeds(setDoc(doc(db, uPath), userDoc({ displayName: 'a'.repeat(120) })));
    await assertFails(setDoc(doc(db, uPath), userDoc({ pending: ['s0', 's1', 's2', 's0', 's1', 's2'] })));
    await assertSucceeds(setDoc(doc(db, uPath), userDoc({ pending: ['s0', 's1', 's2', 's0', 's1'] })));
    await assertFails(setDoc(doc(db, uPath), userDoc({ displayName: 123 })));
    await assertFails(setDoc(doc(db, uPath), userDoc({ pending: 'noi' })));
    await assertFails(setDoc(doc(db, uPath), userDoc({ createdAt: 'hom-qua' })));
  });

  // Follow-up PR #89 (L1): phần tử pending phải là chuỗi ngắn.
  test('(L1) pending: phần tử không phải chuỗi bị từ chối', async () => {
    const db = verified();
    // Mảng lồng nhau bị SDK chặn trước khi tới rules ("Nested arrays"), nên không đưa vào đây.
    for (const bad of [[123], [true], [null], [{ a: 1 }], ['s0', 7], ['s0', 's1', 's2', 's3', { x: 1 }]]) {
      await assertFails(setDoc(doc(db, uPath), userDoc({ pending: bad })));
    }
    // Phần tử thứ 6 không được lọt qua (rules chỉ kiểm 5 vị trí đầu, size <= 5 chặn phần còn lại).
    await assertFails(setDoc(doc(db, uPath), userDoc({ pending: ['s0', 's1', 's2', 's0', 's1', { x: 1 }] })));
    await assertFails(setDoc(doc(db, uPath), userDoc({ pending: ['s0', 's1', 's2', 's0', 's1', 'y'.repeat(5000)] })));
  });

  test('(L1) pending: phần tử quá dài bị từ chối; id slot và id legacy hợp lệ', async () => {
    const db = verified();
    await assertFails(setDoc(doc(db, uPath), userDoc({ pending: ['x'.repeat(200)] })));
    await assertFails(setDoc(doc(db, uPath), userDoc({ pending: ['s0', 'y'.repeat(1000)] })));
    await assertSucceeds(setDoc(doc(db, uPath), userDoc({ pending: ['s0', 's1', LEGACY_ID] })));
    await assertSucceeds(setDoc(doc(db, uPath), userDoc({ pending: ['a'.repeat(64)] })));
  });

  test('(L1) pending: updateDoc cũng bị ràng buộc phần tử', async () => {
    await seedBackup('s0');
    const db = verified();
    await assertFails(updateDoc(doc(db, uPath), { pending: [42] }));
    await assertFails(updateDoc(doc(db, uPath), { pending: ['z'.repeat(300)] }));
  });
});

// --- (3)(4) chưa xác minh / thiếu claim -----------------------------------
for (const [label, ctx] of [
  ['(3) email_verified:false', unverified],
  ['(4) thiếu claim email_verified', noClaim],
]) {
  describe(label, () => {
    test('không tạo được users, manifest, chunk', async () => {
      const db = ctx();
      await assertFails(setDoc(doc(db, uPath), userDoc()));
      await assertFails(setDoc(doc(db, bPath('s0')), manifest()));
      await assertFails(setDoc(doc(db, cPath('s0', 0)), chunk()));
    });

    test('không cập nhật được users, manifest, chunk đã có', async () => {
      await seedBackup('s0');
      const db = ctx();
      await assertFails(setDoc(doc(db, uPath), userDoc()));
      await assertFails(updateDoc(doc(db, uPath), { displayName: 'x' }));
      await assertFails(setDoc(doc(db, bPath('s0')), manifest({ sizeBytes: 5 })));
      await assertFails(setDoc(doc(db, cPath('s0', 0)), chunk()));
    });
  });
}

// --- L5: email_verified phải là boolean true, chuỗi 'true' không đủ -------
describe('L5 email_verified kiểu chuỗi', () => {
  const strTrue = () =>
    env.authenticatedContext(OWNER, { email_verified: 'true' }).firestore();

  test("token email_verified:'true' không tạo được users, manifest, chunk", async () => {
    const db = strTrue();
    await assertFails(setDoc(doc(db, uPath), userDoc()));
    await assertFails(setDoc(doc(db, bPath('s0')), manifest()));
    await assertFails(setDoc(doc(db, cPath('s0', 0)), chunk()));
  });

  test("token email_verified:'true' không cập nhật được tài liệu đã có", async () => {
    await seedBackup('s0');
    const db = strTrue();
    await assertFails(setDoc(doc(db, uPath), userDoc()));
    await assertFails(setDoc(doc(db, bPath('s0')), manifest({ sizeBytes: 5 })));
    await assertFails(setDoc(doc(db, cPath('s0', 0)), chunk()));
  });
});

// --- (5-7) người khác, (8) chưa đăng nhập: toàn bộ thao tác ----------------
describe('(5-8) người khác và chưa đăng nhập', () => {
  beforeEach(() => seedBackup('s0'));

  for (const [label, ctx] of [['người khác (đã xác minh)', other], ['chưa đăng nhập', anon]]) {
    test(`${label}: đọc, list, ghi, xóa mọi đường dẫn đều bị từ chối`, async () => {
      const db = ctx();
      await assertFails(getDoc(doc(db, uPath)));
      await assertFails(getDoc(doc(db, bPath('s0'))));
      await assertFails(getDoc(doc(db, cPath('s0', 0))));
      await assertFails(getDocs(collection(db, `${uPath}/backups`)));
      await assertFails(getDocs(collection(db, `${bPath('s0')}/chunks`)));
      await assertFails(setDoc(doc(db, uPath), userDoc()));
      await assertFails(setDoc(doc(db, bPath('s1')), manifest()));
      await assertFails(setDoc(doc(db, cPath('s1', 0)), chunk()));
      await assertFails(deleteDoc(doc(db, uPath)));
      await assertFails(deleteDoc(doc(db, bPath('s0'))));
      await assertFails(deleteDoc(doc(db, cPath('s0', 0))));
    });
  }
});

// --- (9)(10) chưa xác minh vẫn đọc và xóa được ------------------------------
describe('(9)(10) chưa xác minh vẫn đọc, xóa dữ liệu của mình', () => {
  for (const [label, ctx] of [['email_verified:false', unverified], ['thiếu claim', noClaim]]) {
    test(`(10) ${label}: đọc và list được`, async () => {
      await seedBackup('s0');
      const db = ctx();
      await assertSucceeds(getDoc(doc(db, uPath)));
      await assertSucceeds(getDoc(doc(db, bPath('s0'))));
      await assertSucceeds(getDoc(doc(db, cPath('s0', 1))));
      const backups = await assertSucceeds(getDocs(collection(db, `${uPath}/backups`)));
      if (backups.size !== 1) throw new Error(`list backups: cần 1, có ${backups.size}`);
      const chunks = await assertSucceeds(getDocs(collection(db, `${bPath('s0')}/chunks`)));
      if (chunks.size !== 2) throw new Error(`list chunks: cần 2, có ${chunks.size}`);
    });

    test(`(9) ${label}: xóa chunks rồi manifest của mình`, async () => {
      await seedBackup('s0');
      const db = ctx();
      await assertSucceeds(deleteDoc(doc(db, cPath('s0', 0))));
      await assertSucceeds(deleteDoc(doc(db, cPath('s0', 1))));
      await assertSucceeds(deleteDoc(doc(db, bPath('s0'))));
    });

    test(`(10) ${label}: xóa users/{uid}`, async () => {
      await seedBackup('s0');
      await assertSucceeds(deleteDoc(doc(ctx(), uPath)));
    });

    test(`(10) ${label}: quy trình xóa tài khoản đầy đủ (list, chunks, manifests, users)`, async () => {
      await seedBackup('s0');
      await seedBackup('s1');
      const db = ctx();
      const backups = await assertSucceeds(getDocs(collection(db, `${uPath}/backups`)));
      for (const b of backups.docs) {
        const cs = await assertSucceeds(getDocs(collection(db, `${b.ref.path}/chunks`)));
        for (const c of cs.docs) await assertSucceeds(deleteDoc(c.ref));
        await assertSucceeds(deleteDoc(b.ref));
      }
      await assertSucceeds(deleteDoc(doc(db, uPath)));
    });
  }

  test('xóa dở dang: chunk không có manifest, chủ chưa xác minh xóa sạch được', async () => {
    await seed([
      [uPath, { displayName: 'An', pending: ['s0'] }],
      [cPath('s0', 0), chunk(8)],
      [cPath('s0', 1), chunk(8)],
    ]);
    const db = unverified();
    const cs = await assertSucceeds(getDocs(collection(db, `${bPath('s0')}/chunks`)));
    if (cs.size !== 2) throw new Error(`cần 2 chunk mồ côi, có ${cs.size}`);
    for (const c of cs.docs) await assertSucceeds(deleteDoc(c.ref));
    await assertSucceeds(deleteDoc(doc(db, uPath)));
  });
});

// --- (11) field lạ -----------------------------------------------------------
describe('(11) field lạ bị từ chối', () => {
  test('users có key lạ', async () => {
    await assertFails(setDoc(doc(verified(), uPath), userDoc({ isAdmin: true })));
  });

  test('manifest có key dư', async () => {
    await assertFails(setDoc(doc(verified(), bPath('s0')), manifest({ counter: 1 })));
  });

  test('chunk có key dư', async () => {
    await assertFails(setDoc(doc(verified(), cPath('s0', 0)), { ...chunk(), note: 'x' }));
  });

  test('cập nhật thêm key lạ vào tài liệu đã có cũng bị từ chối', async () => {
    await seedBackup('s0');
    const db = verified();
    await assertFails(updateDoc(doc(db, uPath), { isAdmin: true }));
    await assertFails(updateDoc(doc(db, bPath('s0')), { counter: 1 }));
    await assertFails(updateDoc(doc(db, cPath('s0', 0)), { note: 'x' }));
  });
});

// --- (12) manifest sai schema ------------------------------------------------
describe('(12) manifest sai schema', () => {
  const without = (k) => {
    const m = manifest();
    delete m[k];
    return m;
  };

  test('manifest hợp lệ ở biên: chunkCount 1 và 12, sizeBytes 1 và 12*921599, schemaVersion 100', async () => {
    const db = verified();
    await assertSucceeds(setDoc(doc(db, bPath('s0')), manifest({ chunkCount: 1 })));
    await assertSucceeds(setDoc(doc(db, bPath('s0')), manifest({ chunkCount: 12 })));
    await assertSucceeds(setDoc(doc(db, bPath('s0')), manifest({ sizeBytes: 1 })));
    await assertSucceeds(setDoc(doc(db, bPath('s0')), manifest({ sizeBytes: 12 * 921599 })));
    await assertSucceeds(setDoc(doc(db, bPath('s0')), manifest({ schemaVersion: 100 })));
  });

  for (const k of ['createdAt', 'appVersion', 'schemaVersion', 'chunkCount', 'sizeBytes', 'sha256']) {
    test(`thiếu field ${k}`, async () => {
      await assertFails(setDoc(doc(verified(), bPath('s0')), without(k)));
    });
  }

  test('sai kiểu', async () => {
    const db = verified();
    await assertFails(setDoc(doc(db, bPath('s0')), manifest({ createdAt: 12345 })));
    await assertFails(setDoc(doc(db, bPath('s0')), manifest({ createdAt: Timestamp.now() })));
    await assertFails(setDoc(doc(db, bPath('s0')), manifest({ appVersion: 1 })));
    await assertFails(setDoc(doc(db, bPath('s0')), manifest({ schemaVersion: '1' })));
    await assertFails(setDoc(doc(db, bPath('s0')), manifest({ chunkCount: '2' })));
    await assertFails(setDoc(doc(db, bPath('s0')), manifest({ sizeBytes: 1000.5 })));
    await assertFails(setDoc(doc(db, bPath('s0')), manifest({ sha256: 123 })));
  });

  test('sha256 sai độ dài (63, 65, rỗng)', async () => {
    const db = verified();
    await assertFails(setDoc(doc(db, bPath('s0')), manifest({ sha256: 'a'.repeat(63) })));
    await assertFails(setDoc(doc(db, bPath('s0')), manifest({ sha256: 'a'.repeat(65) })));
    await assertFails(setDoc(doc(db, bPath('s0')), manifest({ sha256: '' })));
  });

  // Follow-up PR #89 (L2): sha256 phải là 64 ký tự hex.
  test('(L2) sha256 đủ 64 ký tự nhưng không phải hex bị từ chối', async () => {
    const db = verified();
    for (const bad of ['g'.repeat(64), 'z'.repeat(64), '!'.repeat(64), ' '.repeat(64), `${'a'.repeat(63)}-`]) {
      await assertFails(setDoc(doc(db, bPath('s0')), manifest({ sha256: bad })));
    }
  });

  test('(L2) sha256 hex thật (chữ thường) vẫn được ghi', async () => {
    const db = verified();
    await assertSucceeds(setDoc(doc(db, bPath('s0')), manifest({ sha256: 'abcdef0123456789'.repeat(4) })));
    await assertSucceeds(setDoc(doc(db, bPath('s1')), manifest({ sha256: '0'.repeat(64) })));
  });

  test('chunkCount 0, 13, âm', async () => {
    const db = verified();
    await assertFails(setDoc(doc(db, bPath('s0')), manifest({ chunkCount: 0 })));
    await assertFails(setDoc(doc(db, bPath('s0')), manifest({ chunkCount: 13 })));
    await assertFails(setDoc(doc(db, bPath('s0')), manifest({ chunkCount: -1 })));
  });

  test('sizeBytes 0, vượt 12*921599, âm', async () => {
    const db = verified();
    await assertFails(setDoc(doc(db, bPath('s0')), manifest({ sizeBytes: 0 })));
    await assertFails(setDoc(doc(db, bPath('s0')), manifest({ sizeBytes: 12 * 921599 + 1 })));
    await assertFails(setDoc(doc(db, bPath('s0')), manifest({ sizeBytes: -5 })));
  });

  test('schemaVersion 0, 101; appVersion > 32 ký tự; createdAt > 40 ký tự', async () => {
    const db = verified();
    await assertFails(setDoc(doc(db, bPath('s0')), manifest({ schemaVersion: 0 })));
    await assertFails(setDoc(doc(db, bPath('s0')), manifest({ schemaVersion: 101 })));
    await assertFails(setDoc(doc(db, bPath('s0')), manifest({ appVersion: 'v'.repeat(33) })));
    await assertSucceeds(setDoc(doc(db, bPath('s0')), manifest({ appVersion: 'v'.repeat(32) })));
    await assertFails(setDoc(doc(db, bPath('s0')), manifest({ createdAt: '2'.repeat(41) })));
  });
});

// --- (13) kích thước chunk ---------------------------------------------------
describe('(13) kích thước chunk', () => {
  test('921599 byte được, 921600 byte bị từ chối', async () => {
    const db = verified();
    await assertSucceeds(setDoc(doc(db, cPath('s0', 0)), chunk(MAX_CHUNK)));
    await assertFails(setDoc(doc(db, cPath('s0', 1)), chunk(MAX_CHUNK + 1)));
  });

  test('data là string hoặc thiếu data bị từ chối', async () => {
    const db = verified();
    await assertFails(setDoc(doc(db, cPath('s0', 0)), { data: 'chuoi' }));
    await assertFails(setDoc(doc(db, cPath('s0', 0)), {}));
  });
});

// --- (14)(15)(17) allowlist ID, chặn orphan ----------------------------------
describe('(14) backupId ngoài allowlist', () => {
  for (const id of ['s3', LEGACY_ID, 'x', 'S0', 's00', 's']) {
    test(`'${id}': không tạo manifest và chunk (orphan)`, async () => {
      const db = verified();
      await assertFails(setDoc(doc(db, bPath(id)), manifest()));
      await assertFails(setDoc(doc(db, cPath(id, 0)), chunk()));
    });
  }

  for (const id of ['s0', 's1', 's2']) {
    test(`slot '${id}': tạo được manifest và chunk`, async () => {
      const db = verified();
      await assertSucceeds(setDoc(doc(db, cPath(id, 0)), chunk()));
      await assertSucceeds(setDoc(doc(db, bPath(id)), manifest()));
    });
  }
});

describe('(15) chunkId ngoài 0..11', () => {
  for (const i of ['12', 'abc', '-1', '01', '100', '1.5']) {
    test(`chunkId '${i}' bị từ chối`, async () => {
      await assertFails(setDoc(doc(verified(), cPath('s0', i)), chunk()));
    });
  }

  test('0..11 được, tức 12 chunk tối đa mỗi slot', async () => {
    const db = verified();
    for (let i = 0; i < 12; i++) await assertSucceeds(setDoc(doc(db, cPath('s0', i)), chunk()));
  });
});

describe('(17) không tạo orphan chunk vô hạn', () => {
  test('20 backupId lạ (id dài và id chữ) đều bị từ chối', async () => {
    const db = verified();
    for (let n = 0; n < 20; n++) {
      await assertFails(setDoc(doc(db, cPath(`${LEGACY_ID}${n}`, 0)), chunk()));
      await assertFails(setDoc(doc(db, cPath(`la-${n}`, 0)), chunk()));
    }
  });

  test('20 chunkId lạ dưới slot hợp lệ đều bị từ chối', async () => {
    const db = verified();
    for (let n = 12; n < 32; n++) await assertFails(setDoc(doc(db, cPath('s0', n)), chunk()));
  });

  test('tổng số chunk tạo được tối đa 3 slot × 12 = 36', async () => {
    const db = verified();
    let ok = 0;
    for (const s of ['s0', 's1', 's2', 's3', 's4']) {
      for (let i = 0; i < 14; i++) {
        try {
          await setDoc(doc(db, cPath(s, i)), chunk(4));
          ok++;
        } catch {
          // bị luật từ chối: đúng với slot/chunk ngoài allowlist
        }
      }
    }
    if (ok !== 36) throw new Error(`cần đúng 36 chunk tạo được, có ${ok}`);
  });
});

// --- (18) đường dẫn ngoài phạm vi -------------------------------------------
describe('(18) đường dẫn ngoài phạm vi (không match đệ quy)', () => {
  const OUT = [
    `${uPath}/khac/x`,
    `${bPath('s0')}/la/x`,
    `${cPath('s0', 0)}/sau/x`,
    'public/x',
    `users/${OTHER}/khac/x`,
  ];
  beforeEach(() =>
    seed([
      [`${uPath}/khac/x`, { a: 1 }],
      [`${bPath('s0')}/la/x`, { a: 1 }],
    ]),
  );

  for (const p of OUT) {
    test(`'${p}' bị từ chối đọc, ghi, xóa (chủ đã xác minh)`, async () => {
      const db = verified();
      await assertFails(getDoc(doc(db, p)));
      await assertFails(setDoc(doc(db, p), { a: 1 }));
      await assertFails(deleteDoc(doc(db, p)));
    });
  }

  test('chủ chưa xác minh cũng không đọc/xóa được đường dẫn lạ', async () => {
    const db = unverified();
    await assertFails(getDoc(doc(db, `${uPath}/khac/x`)));
    await assertFails(deleteDoc(doc(db, `${bPath('s0')}/la/x`)));
  });
});

// --- (19) không có counter ----------------------------------------------------
// Ghi nhận: thiết kế không có tài liệu bộ đếm nào (quota, số bản sao lưu...) để client
// sửa. Hạn mức = 3 slot × 12 chunk + 3 manifest, do allowlist ID ép buộc (test (14)(15)(17)).
test('(19) key kiểu bộ đếm (backupCount, quota) bị từ chối ở users', async () => {
  const db = verified();
  await assertFails(setDoc(doc(db, uPath), userDoc({ backupCount: 0 })));
  await assertFails(setDoc(doc(db, uPath), userDoc({ quota: 999 })));
});

// --- (20) backup hợp lệ đọc lại + bản cũ -----------------------------------------
describe('(20) backup hợp lệ và bản cũ', () => {
  test('slot s0: 2 chunk + manifest ghi rồi đọc lại đủ', async () => {
    const db = verified();
    await assertSucceeds(setDoc(doc(db, uPath), userDoc({ pending: ['s0'] })));
    await assertSucceeds(setDoc(doc(db, cPath('s0', 0)), chunk(100)));
    await assertSucceeds(setDoc(doc(db, cPath('s0', 1)), chunk(50)));
    await assertSucceeds(setDoc(doc(db, bPath('s0')), manifest({ chunkCount: 2, sizeBytes: 150 })));
    await assertSucceeds(setDoc(doc(db, uPath), userDoc({ pending: [] })));

    const m = await assertSucceeds(getDoc(doc(db, bPath('s0'))));
    if (m.data().chunkCount !== 2) throw new Error('manifest đọc lại sai chunkCount');
    const cs = await assertSucceeds(getDocs(collection(db, `${bPath('s0')}/chunks`)));
    if (cs.size !== 2) throw new Error(`cần 2 chunk, có ${cs.size}`);
    const sizes = cs.docs.map((d) => d.data().data.toUint8Array().length).sort((a, b) => a - b);
    if (sizes[0] !== 50 || sizes[1] !== 100) throw new Error(`kích thước chunk sai: ${sizes}`);
  });

  describe('bản CŨ (backupId = microsecondsSinceEpoch)', () => {
    beforeEach(() => seedBackup(LEGACY_ID));

    for (const [label, ctx] of [['đã xác minh', verified], ['chưa xác minh', unverified]]) {
      test(`${label}: đọc, list được`, async () => {
        const db = ctx();
        await assertSucceeds(getDoc(doc(db, bPath(LEGACY_ID))));
        await assertSucceeds(getDoc(doc(db, cPath(LEGACY_ID, 0))));
        const list = await assertSucceeds(getDocs(collection(db, `${uPath}/backups`)));
        if (list.size !== 1) throw new Error(`cần 1 bản cũ, có ${list.size}`);
        const cs = await assertSucceeds(getDocs(collection(db, `${bPath(LEGACY_ID)}/chunks`)));
        if (cs.size !== 2) throw new Error(`cần 2 chunk cũ, có ${cs.size}`);
      });

      test(`${label}: xóa chunks rồi manifest được`, async () => {
        const db = ctx();
        await assertSucceeds(deleteDoc(doc(db, cPath(LEGACY_ID, 0))));
        await assertSucceeds(deleteDoc(doc(db, cPath(LEGACY_ID, 1))));
        await assertSucceeds(deleteDoc(doc(db, bPath(LEGACY_ID))));
      });
    }

    test('không ghi được (kể cả cập nhật) manifest và chunk id dài, dù đã xác minh', async () => {
      const db = verified();
      await assertFails(setDoc(doc(db, bPath(LEGACY_ID)), manifest()));
      await assertFails(updateDoc(doc(db, bPath(LEGACY_ID)), { sizeBytes: 5 }));
      await assertFails(setDoc(doc(db, cPath(LEGACY_ID, 0)), chunk()));
      await assertFails(setDoc(doc(db, cPath(LEGACY_ID, 5)), chunk()));
    });
  });
});
