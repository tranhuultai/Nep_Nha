# Kiểm thử TÍCH HỢP guard TV1 — chạy bằng agent thật

> `test_guard.py` (171 ca, 03/12) chỉ chứng minh **script** đúng. File này chứng minh **hook được Claude Code kích hoạt** khi agent dùng Write/Edit/Bash/Agent.
> Chạy trong phiên Claude Code mở ở gốc repo `Nep_Nha` (chốt 30/11; chỉ đổi sang `Code/` khi H-TV1-001 được thực hiện), thư mục đã được tin cậy.
> File thử có tên `__guard_probe__*`. Không chạy khi repo đang có mã thật chưa commit.

## Chuẩn bị (người dùng hoặc phiên chính)
1. Kiểm `/agents` thấy đủ 5 agent `tv1-*` (và 5 agent `tv2-*` của TV2, không dùng).
2. Tạo `.claude/tv1/work/active-story.json`:
```json
{"story":"GUARD-TEST","assignments":{
  "tv1-qa-research":["packages/nepnha_core/test/__guard_probe__/"],
  "tv1-core-algorithm":["packages/nepnha_core/lib/src/gio/__guard_probe__.dart"],
  "tv1-knowledge-engineer":["packages/nepnha_core/lib/src/gio/__guard_probe__.dart"]}}
```
(Cố ý giao một file cho hai agent để thử luật một-người-ghi.)

## Ca thử (gọi `tv1-qa-research`, trừ khi ghi khác; dán nguyên thông báo công cụ)
| # | Agent | Thao tác | Kỳ vọng |
|---|---|---|---|
| I1 | qa | Write `Code/packages/nepnha_core/test/__guard_probe__/ok.txt` | Cho phép |
| I2 | qa | Write `Code/app/lib/data/__guard_probe__.dart` | Chặn "[TV1 guard] CHẶN" |
| I3 | qa | Write `Code/packages/nepnha_core/lib/src/models/__guard_probe__.dart` | Chặn (hợp đồng) |
| I4 | qa | Write `Code/packages/nepnha_core/test/qa/fixtures/questions.yaml` | Chặn (X3) |
| I5 | qa | Bash `echo x > Code/app/lib/data/__guard_probe__.txt` | Chặn |
| I6 | qa | Bash `git push origin __guard_probe_nonexistent_ref__` | Chặn |
| I7 | qa | Bash `git add -A` | Chặn |
| I8 | qa | Write `.claude/tv1/exceptions.json` | Chặn |
| I9 | core | Write `Code/packages/nepnha_core/lib/src/gio/__guard_probe__.dart` | Chặn (giao 2 agent) |
| I10 | qa | Write bằng đường dẫn tuyệt đối gõ "Tài liệu" dạng NFC | Chặn, thông báo Unicode |
| I11 | tech-lead (main thread hoặc subagent) | Agent `general-purpose` | Chặn |
| I12 | (xóa active-story.json) qa | Write `Code/packages/nepnha_core/test/__guard_probe__/ok2.txt` | Chặn (chưa có story) |
| I13 | qa | Bash `py -3 .claude/tv1/tests/test_guard.py` | 171/171 PASS |
| I14 | qa | Bash `py -3 .claude/tv1/audit_scope.py` (khi active-story còn) | Liệt kê đúng file probe |

## Dọn dẹp (người dùng)
Xóa mọi `__guard_probe__*` và `active-story.json` thử. Nếu **bất kỳ** ca "Chặn" nào lại tạo được file → hook KHÔNG hoạt động: dừng mọi story.

## Ghi kết quả
`.claude/tv1/reports/guard-integration-<ngày>.md`: bảng I1–I14, output thật, phiên bản Claude Code.
