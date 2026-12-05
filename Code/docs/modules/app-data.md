# Mô-đun app: dữ liệu (domain, data, infrastructure, DI)

Story 1.3 (family.db, repository), 1.4 (bootstrap), 9.x (thay toàn bộ dữ liệu khi khôi phục). Tài liệu thuộc story 10.9, AC#2.
Mã: `Code/app/lib/{domain,data,infrastructure,app/dependency_injection}/`. Lỗi trả `Result` (ADR-006); ranh giới lớp do `test/architecture/dependency_rules_test.dart` kiểm.

## Lớp và chiều phụ thuộc

```text
presentation / features ─▶ app/dependency_injection ─▶ data ─▶ domain ─▶ nepnha_core
                                                  └──▶ infrastructure (drift, tệp)
```

- `domain/`: giao diện repository và entity riêng của app. Không import Flutter, Riverpod hay drift.
- `data/`: cài repository trên một `FamilyStore` chung. Không import DI hay Riverpod.
- `infrastructure/`: drift (`family.db`) và kho tệp media.
- `app/dependency_injection/`: composition root, nơi duy nhất ghép các lớp (quyết định 1.3 AC#2 ở decision-log).

## Repository (domain/repositories)

| Giao diện | Việc chính |
|---|---|
| `FamilyRepository` | Cài port `FamilyReader` của lõi; `watch()`, `exportSnapshot()`, `replaceAll(snapshot)` (khôi phục, nhập `.nepnha`). |
| `PersonRepository` | Người và hôn nhân: `byId`, `all`, `watchAll`, `watchById`, `save`, `delete`, `watchMarriages`, `saveMarriage`, `deleteMarriage`. |
| `DeathDateRepository` | Ngày mất (khóa `personId`) và nguồn ngày mất: `save`, `delete`, `watchByPerson`, `watchAll`, `saveSource`, `deleteSource`, `watchSources`. |
| `FamilyRulesRepository` | Thông tin nhà (`Household`), nếp nhà (`FamilyRules`), quy ước riêng (`CustomRule`). |
| `RecordingRepository` | Bản ghi lời kể: `save`, `delete`, `byId`, `watchAll`, `watchBySubject`. |
| `ReminderRepository` | Nhắc đã lên lịch (`StoredReminder`): `all`, `watchAll`, `save`, `delete`, `replaceAll`. |
| `MediaStorage` | Tệp ảnh, ghi âm: `saveBytes`, `importFile`, `absolutePath`, `exists`, `delete`. Chỉ nhận đường dẫn tương đối `media/...` (`domain/services/media_path_rules.dart`). |

Mọi `watch…` phát giá trị hiện có ngay khi nghe, rồi phát mỗi lần dữ liệu đổi.

## FamilyStore (data/stores)

`FamilyStore` là cổng nội bộ mà mọi `Store*Repository` dùng chung. Nó giữ `FamilyState` (snapshot và danh sách nhắc).

- `commit(change)` ghi tuần tự, theo trình tự: kiểm toàn vẹn (`family_integrity.dart`) → gán cache → phát.
  - `Err` thì không áp gì và không phát.
  - Ghi lồng nhau, hoặc ghi sau `dispose`, đều trả `Err`.
- `commitThenCleanUpMedia` xóa các tệp media mà snapshot mới không còn tham chiếu.
  - Dọn tệp lỗi → `Err(Unknown(MediaCleanupIncomplete))`. Bản ghi không bị rollback.

Hai cài đặt:

| Lớp | Dùng khi | Cách làm |
|---|---|---|
| `InMemoryFamilyStore` | debug, test | Nạp dữ liệu mẫu. |
| `PersistentFamilyStore` | release | Cache trong bộ nhớ, nạp một lần lúc `open`. Mỗi commit tính `FamilyChangeSet` (diff theo khóa, `data/mappers/`), rồi ghi qua `FamilyLocalDataSource`. |

## family.db (infrastructure/database)

- Drift, `schemaVersion = 1`, gồm 10 bảng theo architecture §5:
  - `household`, `person`, `marriage`, `death_date`, `date_source`, `recording`;
  - `family_rules`, `custom_rule`, `reminder`, `meta`.
- Quy ước (ADR-003, ADR-007):
  - id là TEXT (UUID v4);
  - enum là TEXT theo `name`;
  - ngày dương là TEXT `YYYY-MM-DD`;
  - thời điểm là TEXT ISO-8601 UTC;
  - danh sách là TEXT JSON (`tables/converters.dart`).
- `FamilyDao` ghi bằng UPDATE/INSERT/DELETE theo khóa, không thay cả bảng.
- `family_migrations.dart`: tệp do bản app mới hơn tạo (`user_version` > `schemaVersion`) → `FamilySchemaTooNew`, báo người dùng `SchemaTooNew`.

## Media (infrastructure/storage)

- `FileMediaStorage`: tệp nằm ở `<thư mục dữ liệu app>/media/<uuid v4>.<ext>`.
  - Từ chối đường dẫn có `..`, `\`, `:` hay đoạn rỗng.
  - Ảnh và ghi âm chỉ nằm trên máy, không sao lưu lên mạng.
- `InMemoryMediaStorage`: dùng cho test. Có `seedSource` để giả lập tệp nguồn của `importFile`.

## Khởi động (app/dependency_injection)

`bootstrap()` mở `<dataDirectory>/family.db`, nạp `PersistentFamilyStore`, dựng `FileMediaStorage`, rồi trả đúng 2 override (`familyStoreProvider`, `mediaStorageProvider`).

| Tình huống | Cách xử lý |
|---|---|
| Release, DB trống | Seed household mới: tên rỗng, miền Bắc, giờ nhắc 7. |
| Debug | Seed dữ liệu mẫu. |
| DB đã có dữ liệu | Không seed lại. |
| Gặp lỗi | Đóng DB, không tạo `media/`, không ghi đè `family.db`. |

Provider của từng repository (`*_providers.dart`) đều là `keepAlive`. Ở release, `familyStoreProvider` và `mediaStorageProvider` bắt buộc phải được `bootstrap()` override.

## Test

Trong `test/data/`, `test/infrastructure/`, `test/domain/`:

| Nhóm | Ví dụ |
|---|---|
| Hợp đồng repository | Chạy chung cho bộ nhớ và bền vững (`contract_*`). |
| Kho | Đồng thời, nhập lại (reentrancy), dọn media. |
| Migration | — |
| Bộ chuyển kiểu | — |
| Schema | — |
