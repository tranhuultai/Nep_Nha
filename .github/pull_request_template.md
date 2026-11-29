## Story

Mã story: `<epic>.<story>` (ví dụ `1.1`). Tiêu đề commit: `<MÃ-STORY>: <mô tả>` (ADR-015).
File story: `Code/bmad-output/stories/<...>.story.md`

## Acceptance Criteria

- [ ] AC #1:
- [ ] AC #2:
- [ ] AC #...

AC chưa đạt (ghi lý do, không đánh dấu đạt khi chưa có bằng chứng):

## Kết quả kiểm thử (dán output thật, có exit code)

```text
flutter analyze:
flutter test:
dart analyze --fatal-infos (lõi):
dart test (lõi):
build (nếu có):
```

## File ngoài Owned Scope

Liệt kê mọi file sửa/tạo ngoài Owned Scope của story, kèm lý do và người đồng ý (nếu có). Không có thì ghi "không".

-

## Kiểm bảo mật

- [ ] Không có bí mật trong diff (khóa API `AIza…`, token `ghp_…`, `-----BEGIN`, `storePassword`, mật khẩu).
- [ ] Không commit `google-services.json`, `key.properties`, `*.jks`, `*.keystore`, `.env*`.
- [ ] Không commit mã sinh `*.g.dart`, `*.freezed.dart`.
- [ ] Lõi `nepnha_core` không import Flutter/Firebase/drift (ADR-002).

## Ghi chú cho người review
