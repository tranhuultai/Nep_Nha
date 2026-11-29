/// Gia phả mẫu thử 4 đời, 25 người, nhân vật hư cấu (thuyết minh §5.1.4: ông cố Lộc, ông nội Khang,
/// bà nội Hòa). Ngày âm ở đây là giá trị mẫu, không suy từ lịch thật; không dùng làm đáp án đổi lịch.
library;

import '../nepnha_core.dart';

const _household = '08476c27-1a7f-43a9-beeb-40a98dba50f4';

// Đời 1
const locId = 'ff06b14f-2bc7-4364-9cec-8e5daa0d4d48';
const baCoId = 'bd5b8228-9164-4b4f-8768-99585bcd06e5';
// Đời 2
const khangId = 'f3e0104d-58ce-4b14-8cc2-d0260461d927';
const hoaId = '38a3e774-bbd2-4960-a84c-225233ce5885';
const maiId = 'd9b1567d-397d-466e-bfa9-5f6119586212';
const phucId = '870b7671-ee31-477e-81fc-addcd6037992';
const senId = 'a375b30e-201b-4be8-bdac-e9d1c41bbccc';
const dinhId = 'eb023027-bbd0-42bc-92bb-8a134746b16e';
// Đời 3
const minhId = '112f5bf2-368f-46a8-a75b-ebf436353f57';
const lanId = '7d5f03a8-a453-4cac-ac7c-018c2df819fd';
const hanhId = 'fc24f915-5a47-430b-b246-ccd95d673b33';
const tungId = 'e91b0dd0-c78b-4b59-ae44-99cec9f5a369';
const namId = '7657f501-d7b0-445b-bdf4-6bb573b37042';
const thuId = '84c27b11-6f40-4563-8a0b-19c9624450dc';
const quangId = 'f6935ea5-cbe0-4692-a68c-72e3521be626';
const yenId = 'c82ed465-6609-4e56-8ede-07db290da365';
const baoId = '9f017ad5-ced3-4fcb-8a2e-95907470217b';
// Đời 4
const anId = '455f4bcb-fe6e-4e3a-9670-47f60855a556';
const binhId = '834205ca-9b5f-4ff1-ba4d-0dae992a855b';
const cuongId = '5da20595-274c-4bfe-baf2-56e3a3579098';
const dungId = '7b69b0d0-5195-4b63-b525-6df76c7c8e8d';
const duyId = 'fb2dc16f-211d-42e1-ac80-c37f509bc1c8';
const khoiId = 'a4a9aab2-0c68-4856-816c-fd5bdfef0147';
const ngocId = 'f9be7dc4-71bb-4732-84ad-591d1c03de4a';
const phongId = '56ce1376-a0a2-45d0-8f1b-5f17e32bf58e';

const _m = Gender.male;
const _f = Gender.female;

FamilySnapshot sampleFamily() => FamilySnapshot(
  household: const Household(
    id: _household,
    name: 'Nhà họ Trần (mẫu thử)',
    regionDefault: Region.north,
  ),
  persons: const [
    Person(
      id: locId,
      fullName: 'Trần Văn Lộc',
      gender: _m,
      birthYear: 1898,
      isLiving: false,
      hometown: 'Nam Định',
    ),
    Person(
      id: baCoId,
      fullName: '',
      isUnknownName: true,
      gender: _f,
      isLiving: false,
      needsInfo: true,
    ),
    Person(
      id: khangId,
      fullName: 'Trần Văn Khang',
      gender: _m,
      fatherId: locId,
      motherId: baCoId,
      birthOrder: 1,
      birthYear: 1935,
      isLiving: false,
    ),
    Person(id: hoaId, fullName: 'Nguyễn Thị Hòa', gender: _f, birthYear: 1940),
    Person(
      id: maiId,
      fullName: 'Trần Thị Mai',
      gender: _f,
      fatherId: locId,
      motherId: baCoId,
      birthOrder: 2,
      birthYear: 1938,
      isLiving: false,
    ),
    Person(
      id: phucId,
      fullName: 'Trần Văn Phúc',
      gender: _m,
      fatherId: locId,
      motherId: baCoId,
      birthOrder: 3,
      birthYear: 1942,
      isLiving: false,
      burialPlace: 'Sài Gòn',
    ),
    Person(id: senId, fullName: 'Lê Thị Sen', gender: _f, birthYear: 1945),
    Person(
      id: dinhId,
      fullName: 'Phạm Văn Định',
      gender: _m,
      birthYear: 1936,
      isLiving: false,
    ),
    Person(
      id: minhId,
      fullName: 'Trần Văn Minh',
      gender: _m,
      fatherId: khangId,
      motherId: hoaId,
      birthOrder: 1,
      birthYear: 1962,
    ),
    Person(id: lanId, fullName: 'Đỗ Thị Lan', gender: _f, birthYear: 1965),
    Person(
      id: hanhId,
      fullName: 'Trần Thị Hạnh',
      gender: _f,
      fatherId: khangId,
      motherId: hoaId,
      birthOrder: 2,
      birthYear: 1966,
    ),
    Person(id: tungId, fullName: 'Võ Văn Tùng', gender: _m, birthYear: 1963),
    Person(
      id: namId,
      fullName: 'Trần Văn Nam',
      gender: _m,
      fatherId: khangId,
      motherId: hoaId,
      birthOrder: 3,
      birthYear: 1970,
    ),
    Person(
      id: thuId,
      fullName: 'Phạm Thị Thu',
      gender: _f,
      fatherId: dinhId,
      motherId: maiId,
      birthOrder: 1,
      birthYear: 1960,
    ),
    Person(
      id: quangId,
      fullName: 'Trần Văn Quang',
      gender: _m,
      fatherId: phucId,
      motherId: senId,
      birthOrder: 1,
      birthYear: 1968,
    ),
    Person(id: yenId, fullName: 'Hoàng Thị Yến', gender: _f, birthYear: 1970),
    Person(
      id: baoId,
      fullName: 'Trần Văn Bảo',
      gender: _m,
      fatherId: phucId,
      motherId: senId,
      birthOrder: 2,
      birthYear: 1971,
    ),
    Person(
      id: anId,
      fullName: 'Trần Văn An',
      gender: _m,
      fatherId: minhId,
      motherId: lanId,
      birthOrder: 1,
      birthYear: 1990,
      isSelf: true,
    ),
    Person(
      id: binhId,
      fullName: 'Trần Thị Bình',
      gender: _f,
      fatherId: minhId,
      motherId: lanId,
      birthOrder: 2,
      birthYear: 1993,
    ),
    Person(
      id: cuongId,
      fullName: 'Trần Văn Cường',
      gender: _m,
      fatherId: minhId,
      motherId: lanId,
      birthOrder: 3,
      birthYear: 1998,
    ),
    Person(
      id: dungId,
      fullName: 'Võ Thị Dung',
      gender: _f,
      fatherId: tungId,
      motherId: hanhId,
      birthOrder: 1,
      birthYear: 1992,
    ),
    Person(
      id: duyId,
      fullName: 'Võ Văn Duy',
      gender: _m,
      fatherId: tungId,
      motherId: hanhId,
      birthOrder: 2,
      birthYear: 1995,
    ),
    Person(
      id: khoiId,
      fullName: 'Trần Văn Khôi',
      gender: _m,
      fatherId: namId,
      birthYear: 2000,
      needsInfo: true,
    ),
    Person(
      id: ngocId,
      fullName: 'Trần Thị Ngọc',
      gender: _f,
      fatherId: quangId,
      motherId: yenId,
      birthOrder: 1,
      birthYear: 1996,
    ),
    Person(
      id: phongId,
      fullName: 'Trần Văn Phong',
      gender: _m,
      fatherId: quangId,
      motherId: yenId,
      birthOrder: 2,
      birthYear: 1999,
    ),
  ],
  marriages: const [
    Marriage(
      id: '225a29d5-48d0-49dc-979c-ba431aa30469',
      personAId: locId,
      personBId: baCoId,
      orderIndex: 1,
    ),
    Marriage(
      id: '30b47ebd-6990-4dd6-bfba-b4025425de7d',
      personAId: khangId,
      personBId: hoaId,
      orderIndex: 1,
    ),
    Marriage(
      id: '974a0c19-a3d4-442f-822d-529c38cfce3e',
      personAId: dinhId,
      personBId: maiId,
      orderIndex: 1,
    ),
    Marriage(
      id: 'a060e531-5448-480d-badb-f319de29d05b',
      personAId: phucId,
      personBId: senId,
      orderIndex: 1,
    ),
    Marriage(
      id: 'fe862e44-516c-4f70-916f-4bea02455390',
      personAId: minhId,
      personBId: lanId,
      orderIndex: 1,
    ),
    Marriage(
      id: '9d827492-da77-45fc-a355-c4bef115dbde',
      personAId: tungId,
      personBId: hanhId,
      orderIndex: 1,
    ),
    Marriage(
      id: 'ca6a2523-4258-4bf5-8e72-1ddd4224fbee',
      personAId: quangId,
      personBId: yenId,
      orderIndex: 1,
    ),
  ],
  deathDates: [
    // Chỉ nhớ năm mất (Hỏi kịp §5.1.4).
    const DeathDate(
      personId: locId,
      estimatedYear: 1968,
      region: Region.north,
      status: DateStatus.estimated,
    ),
    const DeathDate(personId: baCoId),
    DeathDate(
      personId: khangId,
      lunarDate: const LunarDate(2019, 10, 25),
      region: Region.north,
      calendarTz: CalendarTz.utc7,
      status: DateStatus.confirmed,
      verified: true,
      confirmedBy: hoaId,
      confirmedAt: DateTime.utc(2026, 11, 20, 2),
    ),
    // Năm 2020 có tháng 4 nhuận: ca BR-06.
    DeathDate(
      personId: maiId,
      lunarDate: const LunarDate(2020, 4, 15, isLeap: true),
      region: Region.north,
      calendarTz: CalendarTz.utc7,
      status: DateStatus.confirmed,
      verified: true,
      confirmedBy: thuId,
      confirmedAt: DateTime.utc(2026, 11, 21, 3),
    ),
    // Mất ở miền Nam năm 1972: chưa đổi sang âm, cần chọn lịch theo Bảng 2.3.
    const DeathDate(
      personId: phucId,
      solarDate: SolarDate(1972, 3, 10),
      region: Region.south,
      status: DateStatus.needsConfirmation,
    ),
    const DeathDate(
      personId: dinhId,
      lunarDate: LunarDate(2005, 7, 3),
      region: Region.north,
      calendarTz: CalendarTz.utc7,
      status: DateStatus.variant,
      verified: true,
    ),
  ],
  dateSources: const [
    DateSource(
      id: 'e7b93988-088d-4d27-a884-ec414257cbf3',
      personId: maiId,
      kind: DateSourceKind.document,
      note: 'Giấy chứng tử (mẫu thử)',
    ),
    DateSource(
      id: 'b7ad5cde-beee-4ba0-a01b-7d67b2605e7e',
      personId: dinhId,
      kind: DateSourceKind.oral,
      note: 'Con gái kể (mẫu thử)',
    ),
    DateSource(
      id: '23c39757-5e4a-48b1-b6b1-f3cd9492e5f8',
      personId: dinhId,
      kind: DateSourceKind.tombstone,
      note: 'Bia mộ ghi lệch một ngày (mẫu thử)',
    ),
  ],
  recordings: [
    Recording(
      id: '16fa222f-08f6-4a0a-8e3b-2c81270c6f98',
      tellerId: hoaId,
      subjectId: khangId,
      filePath: 'media/ghi-am/16fa222f.m4a',
      consentRecorded: true,
      durationSeconds: 312,
      createdAt: DateTime.utc(2026, 11, 28, 9, 30),
    ),
  ],
  familyRules: FamilyRules(
    householdId: _household,
    tienThuongEnabled: true,
    leapMonthRule: LeapMonthRule.regularMonth,
    reminderHour: 7,
    holidaysEnabled: const ['tet-nguyen-dan', 'ram-thang-gieng', 'thanh-minh'],
  ),
  customRules: const [
    CustomRule(
      id: '728aa0fc-c7b9-4e19-8170-b88b5f865c8b',
      householdId: _household,
      title: 'Giỗ ông nội (mẫu thử)',
      body: 'Con cháu về đủ trước 10 giờ sáng.',
    ),
  ],
);
