#!/usr/bin/env python3
"""
Kiểm tra SAU (audit) phạm vi file của story TV1 đang mở. Fork từ .claude/tv2/audit_scope.py.
Bắt các thay đổi mà guard không thấy trước (script tự ghi file, công cụ sinh mã, ghi gián tiếp).

Chạy:  py -3 .claude/tv1/audit_scope.py            (từ thư mục gốc dự án của phiên Claude Code)
Danh sách file thay đổi: `git status --porcelain=v1 -z -uall` chạy từ gốc repo (đường dẫn porcelain luôn
tính từ gốc repo, kể cả khi gốc dự án là Code/), chỉ giữ file có mtime mới hơn active-story.json và
mọi file đã xóa. Không có git: quét mtime.
Mỗi file thay đổi phải: không thuộc vùng cấm (trừ ngoại lệ đã duyệt), nằm trong Code/ hoặc .claude/tv1/,
và được giao cho đúng một agent trong active-story.json, hoặc là file sinh tự động.
Exit 0 = sạch, 1 = có vi phạm, 2 = lỗi.
Giới hạn: mtime có thể bị đổi; file sửa trước lúc mở story không bị quy cho story này.
"""
import os
import re
import subprocess
import sys

sys.dont_write_bytecode = True
reconfigure = getattr(sys.stdout, "reconfigure", None)
if reconfigure:
    reconfigure(encoding="utf-8")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import guard_scope as g  # noqa: E402  (guard của TV1, cùng thư mục)

GENERATED_OK = [r"(^|/)\.dart_tool/", r"(^|/)build/", r"\.g\.dart$", r"\.freezed\.dart$", r"(^|/)pubspec\.lock$",
                r"(^|/)\.flutter-plugins(-dependencies)?$", r"(^|/)\.idea/", r"(^|/)local\.properties$",
                r"(^|/)\.gradle/", r"^\.claude/tv1/(work|reports|handoffs)/", r"(^|/)__pycache__/", r"\.pyc$"]


def git_toplevel(root: str):
    out = subprocess.run(["git", "-C", root, "rev-parse", "--show-toplevel"], capture_output=True, text=True, encoding="utf-8")
    return out.stdout.strip() if out.returncode == 0 else None


def changed_files(root: str, since: float):
    """Danh sách đường dẫn tuyệt đối của file thay đổi sau mốc `since` (và mọi file đã xóa)."""
    top = git_toplevel(root)
    if top:
        out = subprocess.run(["git", "-C", top, "-c", "core.quotepath=off", "status", "--porcelain=v1", "-z", "-uall"],
                             capture_output=True, text=True, encoding="utf-8")
        if out.returncode == 0:
            files, tokens, i = [], out.stdout.split("\0"), 0
            while i < len(tokens):
                entry = tokens[i]
                i += 1
                if len(entry) < 4:
                    continue
                status, path = entry[:2], entry[3:]
                if "R" in status or "C" in status:
                    orig = tokens[i] if i < len(tokens) else ""
                    i += 1
                    if "R" in status and orig:
                        files.append(os.path.join(top, orig))  # đổi tên = xóa file gốc
                full = os.path.join(top, path)
                if not os.path.exists(full) or os.path.getmtime(full) > since:
                    files.append(full)
            return files, "git status (gốc repo) + mtime > active-story.json"
    files = []
    for d, dirs, fs in os.walk(root):
        dirs[:] = [x for x in dirs if x not in (".git", ".dart_tool", "build", "node_modules", ".gradle")]
        files.extend(os.path.join(d, f) for f in fs if os.path.getmtime(os.path.join(d, f)) > since)
    return files, "mtime > active-story.json"


def main() -> int:
    root = g.norm(os.environ.get("CLAUDE_PROJECT_DIR") or os.getcwd())
    active_file = os.path.join(root, ".claude", "tv1", "work", "active-story.json")
    active = g.load_json(root, ".claude", "tv1", "work", "active-story.json")
    if not active:
        print("Không có story TV1 đang mở; không có gì để audit.")
        return 0
    files, source = changed_files(root, os.path.getmtime(active_file))
    assignments = active.get("assignments", {}) or {}
    violations, valid = [], []
    for full in files:
        rel = g.rel_of(g.norm(full), root)
        shown = os.path.relpath(full, root).replace("\\", "/")
        if rel is None:
            violations.append(f"{shown}: NGOÀI GỐC DỰ ÁN (vd .github/, README.md); chỉ người dùng được ghi")
            continue
        if rel.endswith("active-story.json"):
            continue
        if rel.startswith(g.OUTSIDE):
            violations.append(f"{shown}: NGOÀI Code/; agent TV1 không ghi ở đây")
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
    except Exception as e:  # noqa: BLE001
        print(f"Lỗi audit: {type(e).__name__}: {e}")
        sys.exit(2)
