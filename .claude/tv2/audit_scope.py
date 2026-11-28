#!/usr/bin/env python3
"""
Kiểm tra SAU (audit) phạm vi file của story đang mở — bắt các thay đổi mà guard trước-khi-chạy
không thấy được (script tự ghi file, công cụ sinh mã, ghi gián tiếp).

Chạy:  python .claude/tv2/audit_scope.py            (từ gốc repo)
Nguồn danh sách file thay đổi:
  - git repo: `git status --porcelain -uall` (gồm file mới/sửa/xóa, chưa commit)
  - không có git: file có mtime mới hơn active-story.json (mốc mở story)
Mỗi file thay đổi phải: không thuộc GLOBAL_DENY (trừ ngoại lệ đã duyệt) và được giao cho đúng
một agent trong active-story.json, hoặc thuộc danh sách sinh tự động được phép.
Exit 0 = sạch, 1 = có vi phạm, 2 = lỗi.
"""
import json
import os
import re
import subprocess
import sys

sys.dont_write_bytecode = True
try:
    sys.stdout.reconfigure(encoding="utf-8")  # console Windows cp1258 (QA P2)
except Exception:
    pass
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import guard_scope as g  # noqa: E402

# File do công cụ sinh ra, không thuộc scope ai (không commit hoặc commit theo quy ước).
GENERATED_OK = [r"(^|/)\.dart_tool/", r"(^|/)build/", r"\.g\.dart$", r"\.freezed\.dart$", r"(^|/)pubspec\.lock$",
                r"(^|/)\.flutter-plugins(-dependencies)?$", r"(^|/)\.idea/", r"(^|/)local\.properties$",
                r"(^|/)\.gradle/", r"(^|/)gradlew(\.bat)?$", r"(^|/)gradle/wrapper/", r"^\.claude/tv2/(work|reports|handoffs)/",
                r"(^|/)__pycache__/", r"\.pyc$"]


def changed_files(root: str, since: float):
    try:
        # -z + quotepath=off: tên file UTF-8 nguyên văn (không C-quote bát phân) — sửa lỗi I14 (a), QA 28/11 khuya.
        out = subprocess.run(["git", "-C", root, "-c", "core.quotepath=off", "status", "--porcelain=v1", "-z", "-uall"],
                             capture_output=True, text=True, encoding="utf-8")
        if out.returncode == 0:
            files = []
            tokens = out.stdout.split("\0")
            i = 0
            while i < len(tokens):
                entry = tokens[i]
                i += 1
                if len(entry) < 4:
                    continue
                status, path = entry[:2], entry[3:]
                if "R" in status or "C" in status:
                    # với -z, đường dẫn gốc của rename/copy đứng ở token kế tiếp.
                    # Rename = xóa file gốc -> phải xét cả file gốc (QA: git mv ra khỏi vùng cấm).
                    orig = tokens[i] if i < len(tokens) else ""
                    i += 1
                    if "R" in status and orig:
                        files.append(orig)
                full = os.path.join(root, path)
                # Chỉ xét thay đổi SAU khi mở story; file đã xóa (không còn) luôn được xét.
                if not os.path.exists(full) or os.path.getmtime(full) > since:
                    files.append(path)
            return files, "git status + mtime > active-story.json"
    except FileNotFoundError:
        pass
    files = []
    for d, dirs, fs in os.walk(root):
        dirs[:] = [x for x in dirs if x not in (".git", ".dart_tool", "build", "node_modules", ".gradle")]
        for f in fs:
            p = os.path.join(d, f)
            if os.path.getmtime(p) > since:
                files.append(os.path.relpath(p, root))
    return files, "mtime > active-story.json"


def main() -> int:
    root = g.norm(os.environ.get("CLAUDE_PROJECT_DIR") or os.getcwd())
    active_file = os.path.join(root, ".claude", "tv2", "work", "active-story.json")
    active = g.load_json(root, ".claude", "tv2", "work", "active-story.json")
    if not active:
        print("Không có story đang mở — không có gì để audit.")
        return 0
    files, source = changed_files(root, os.path.getmtime(active_file))
    assignments = active.get("assignments", {}) or {}
    violations, valid = [], []
    for f in files:
        rel = g.rel_of(g.resolve(f, root), root)
        if rel is None or rel.endswith("active-story.json"):
            continue
        if any(re.search(p, rel) for p in GENERATED_OK):
            continue
        owners = [a for a, pres in assignments.items() if g.matches_prefix(rel, pres)]
        exc = [a for a in owners if g.exception_for(a, rel, root, active)]
        denied = [m for pat, m in g.GLOBAL_DENY if re.search(pat, rel)]
        if denied and not exc:
            violations.append(f"{rel}: VÙNG CẤM — {denied[0]}")
        elif not owners:
            violations.append(f"{rel}: không được giao cho agent nào trong story {active.get('story')}")
        elif len(owners) > 1:
            violations.append(f"{rel}: giao cho nhiều agent {owners}")
        else:
            valid.append(f"{rel} ({owners[0]}{', ngoại lệ' if exc else ''})")
    print(f"Story: {active.get('story')} · nguồn: {source} · {len(files)} file thay đổi")
    for v in valid:
        print("HỢP LỆ   " + v)
    for v in violations:
        print("VI PHẠM  " + v)
    print("SẠCH" if not violations else f"{len(violations)} vi phạm")
    return 1 if violations else 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as e:
        print(f"Lỗi audit: {e}")
        sys.exit(2)
