#!/usr/bin/env python3
"""
Kiểm thử ĐƠN VỊ cho .claude/tv1/guard_scope.py và audit_scope.py (chạy script thật qua subprocess,
gốc repo giả trong thư mục tạm). Mỗi nhóm ứng với một gạch đầu dòng của PROMPT v3 §15.
Chạy:  py -3 .claude/tv1/tests/test_guard.py
Không thay thế kiểm thử TÍCH HỢP (agent thật gọi Write/Edit/Bash): xem integration-checklist.md.
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True
reconfigure = getattr(sys.stdout, "reconfigure", None)
if reconfigure:
    reconfigure(encoding="utf-8")

HERE = os.path.dirname(os.path.abspath(__file__))
GUARD = os.path.join(HERE, "..", "guard_scope.py")
AUDIT = os.path.join(HERE, "..", "audit_scope.py")
GIT_BASH = r"C:\Program Files\Git\bin\bash.exe"
TMP = tempfile.mkdtemp(prefix="tv1guard_")
ROOT = os.path.join(TMP, "repo")          # bố cục hiện tại: gốc repo có Code/
ROOT2 = os.path.join(TMP, "repo2", "Code")  # bố cục sau khi chuyển .claude vào Code/
VN = "Ta\u0300i li\u00ea\u0323u"           # đúng dạng trên đĩa của thư mục "Tài liệu" máy TV1
ROOT_VN = os.path.join(TMP, VN, "UTH (ws)", "Nep_Nha")
RESULTS = []

S12 = {"story": "1.2.core-contracts", "assignments": {
    "tv1-tech-lead": ["packages/nepnha_core/lib/nepnha_core.dart", "packages/nepnha_core/lib/src/models/",
                      "packages/nepnha_core/lib/src/ports/", "packages/nepnha_core/lib/src/result/",
                      "packages/nepnha_core/lib/testing/", "packages/nepnha_core/pubspec.yaml"],
    "tv1-qa-research": ["packages/nepnha_core/test/models/"],
    "tv1-core-algorithm": [], "tv1-knowledge-engineer": [], "tv1-flutter-developer": []}}
S21 = {"story": "2.1.lunar-converter", "assignments": {
    "tv1-core-algorithm": ["packages/nepnha_core/lib/src/calendar/astro.dart",
                           "packages/nepnha_core/lib/src/calendar/lunar_converter.dart",
                           "packages/nepnha_core/lib/src/calendar/README.md"],
    "tv1-qa-research": ["packages/nepnha_core/test/calendar/converter_test.dart",
                        "packages/nepnha_core/test/calendar/fixtures/reference_dates.yaml"],
    "tv1-tech-lead": ["packages/nepnha_core/lib/src/models/"],
    "tv1-flutter-developer": ["app/lib/features/kinship/link/"]}}
S65 = {"story": "6.5.cards-tho-cung-to-tien", "assignments": {
    "tv1-knowledge-engineer": ["content/cards/tho-cung-to-tien/", "content/sources/tho-cung-to-tien.yaml"]}}
SDUP = {"story": "GUARD-TEST", "assignments": {
    "tv1-core-algorithm": ["packages/nepnha_core/lib/src/gio/x.dart"],
    "tv1-qa-research": ["packages/nepnha_core/lib/src/gio/x.dart"]}}
SPKG = {"story": "PKG-T2-T3", "assignments": {
    "tv1-flutter-developer": ["app/lib/features/today/", "app/lib/features/calendar/", "app/lib/features/family_rules/",
                              "app/lib/features/reminders/", "app/lib/features/export/",
                              "app/lib/services/notification_service.dart", "app/lib/services/ics_service.dart",
                              "app/lib/services/pdf_export_service.dart", "app/lib/services/nepnha_archive_service.dart",
                              "app/lib/services/auth_service.dart", "app/lib/features/person/", "app/assets/fonts/"],
    "tv1-qa-research": ["app/test/features/today/", "app/test/features/export/", "app/test/features/person/",
                        "app/test/services/"]}}
SRES = {"story": "10.6.survey-interviews", "assignments": {"tv1-qa-research": ["docs/research/"]}}


def x6(status="approved", evidence="link comment PR của TV2", story="1.2", expires=""):
    return {"X6": {"status": status, "approval_evidence": evidence, "story": story, "agent": "tv1-tech-lead",
                   "paths": ["packages/nepnha_core/pubspec.yaml"], "expires": expires},
            "X4": {"status": "approved", "approval_evidence": "test", "story": "2.1", "agent": "tv1-tech-lead",
                   "human_only": True, "paths": [".github/workflows/calendar-sweep.yml"]}}


def setup(root, active=None, exceptions=None, raw_active=None):
    work = os.path.join(root, ".claude", "tv1", "work")
    shutil.rmtree(os.path.join(root, ".claude"), ignore_errors=True)
    os.makedirs(work, exist_ok=True)
    if raw_active is not None:
        with open(os.path.join(work, "active-story.json"), "w", encoding="utf-8") as f:
            f.write(raw_active)
    elif active is not None:
        with open(os.path.join(work, "active-story.json"), "w", encoding="utf-8") as f:
            json.dump(active, f)
    if exceptions is not None:
        with open(os.path.join(root, ".claude", "tv1", "exceptions.json"), "w", encoding="utf-8") as f:
            json.dump({"exceptions": exceptions}, f)


def record(ok, name, got, msg=""):
    RESULTS.append(ok)
    print(f"{'PASS' if ok else 'FAIL'} [{got:5}] {name:62} {msg[:88]}")


def run(agent, tool, arg, expect, name, root=None, content=None, contains=None, raw=None, cwd=None):
    root = root or ROOT
    if raw is not None:
        payload = raw
    else:
        if tool in ("Bash", "PowerShell"):
            inp = {"command": arg}
        elif tool in ("Agent", "Task"):
            inp = {"subagent_type": arg, "prompt": "x"}
        else:
            inp = {"file_path": arg if os.path.isabs(arg) else os.path.join(root, arg)}
            if content is not None:
                inp["content"] = content
        payload = json.dumps({"tool_name": tool, "tool_input": inp, "cwd": cwd or root})
    env = dict(os.environ, CLAUDE_PROJECT_DIR=root)
    p = subprocess.run([sys.executable, GUARD, agent], input=payload.encode("utf-8"), capture_output=True, env=env)
    got = "ALLOW" if p.returncode == 0 else "BLOCK" if p.returncode == 2 else f"EXIT{p.returncode}"
    msg = p.stderr.decode("utf-8", "replace").strip().replace("[TV1 guard] CHẶN: ", "")
    ok = got == expect and (contains is None or contains in msg)
    record(ok, name, got, msg)


def touch(root, rel, text="x"):
    path = os.path.join(root, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)


def hook_fail_closed():
    """Chạy đúng chuỗi lệnh hook qua Git Bash: thiếu script / thiếu trình thông dịch phải ra mã 2."""
    if not os.path.exists(GIT_BASH):
        print("SKIP (không có Git Bash) hai ca fail-closed của lệnh hook")
        return
    cases = [("thiếu script guard", 'py -3 "/c/khong-ton-tai/guard_scope.py" tv1-qa-research || exit 2'),
             ("thiếu trình thông dịch", 'py_khong_ton_tai -3 "guard_scope.py" tv1-qa-research || exit 2')]
    for name, cmd in cases:
        p = subprocess.run([GIT_BASH, "-c", cmd], input=b"{}", capture_output=True)
        record(p.returncode == 2, f"hook {name} -> mã 2", "BLOCK" if p.returncode == 2 else f"EXIT{p.returncode}")


def audit_cases():
    repo = os.path.join(TMP, "auditrepo")
    os.makedirs(os.path.join(repo, "Code"), exist_ok=True)
    git = ["git", "-C", repo, "-c", "user.name=t", "-c", "user.email=t@example.invalid", "-c", "core.autocrlf=false"]
    subprocess.run(["git", "init", "-q", repo], check=True)
    touch(repo, "Code/packages/nepnha_core/lib/src/models/old.dart")
    subprocess.run(git + ["add", "-A"], check=True)
    subprocess.run(git + ["commit", "-q", "-m", "init"], check=True)
    setup(repo, {"story": "1.2.core-contracts", "assignments": {
        "tv1-qa-research": ["packages/nepnha_core/test/models/"],
        "tv1-tech-lead": ["packages/nepnha_core/lib/src/models/"]}})
    old = os.path.getmtime(os.path.join(repo, ".claude", "tv1", "work", "active-story.json")) - 10
    os.utime(os.path.join(repo, ".claude", "tv1", "work", "active-story.json"), (old, old))
    touch(repo, "Code/packages/nepnha_core/test/models/ngày_giỗ_test.dart")
    touch(repo, "Code/packages/nepnha_core/lib/src/gio/x.dart")
    touch(repo, "Code/app/lib/data/x.dart")
    touch(repo, "Doc/ghi_chu.md")
    subprocess.run(git + ["mv", "Code/packages/nepnha_core/lib/src/models/old.dart", "Code/app/lib/data/moved.dart"], check=True)
    for root, label in ((repo, "gốc repo"), (os.path.join(repo, "Code"), "gốc Code/")):
        env = dict(os.environ, CLAUDE_PROJECT_DIR=root)
        if root.endswith("Code"):
            setup(root, {"story": "1.2.core-contracts", "assignments": {
                "tv1-qa-research": ["packages/nepnha_core/test/models/"],
                "tv1-tech-lead": ["packages/nepnha_core/lib/src/models/"]}})
            os.utime(os.path.join(root, ".claude", "tv1", "work", "active-story.json"), (old, old))
        p = subprocess.run([sys.executable, AUDIT], capture_output=True, env=env)
        out = p.stdout.decode("utf-8", "replace")
        expect = {
            "file tên tiếng Việt trong phạm vi -> HỢP LỆ": "HỢP LỆ   packages/nepnha_core/test/models/ngày_giỗ_test.dart",
            "file ngoài phân công -> VI PHẠM": "VI PHẠM  packages/nepnha_core/lib/src/gio/x.dart",
            "file vùng TV2 -> VI PHẠM VÙNG CẤM": "VI PHẠM  app/lib/data/x.dart: VÙNG CẤM",
            "đổi tên ra vùng TV2 -> VI PHẠM file mới": "VI PHẠM  app/lib/data/moved.dart",
            "đổi tên: file gốc bị xóa được xét": "packages/nepnha_core/lib/src/models/old.dart",
        }
        if root == repo:
            expect["file ngoài Code/ -> VI PHẠM"] = "Doc/ghi_chu.md: NGOÀI Code/"
        else:
            expect["file ngoài gốc Code/ -> VI PHẠM"] = "../Doc/ghi_chu.md: NGOÀI GỐC DỰ ÁN"
        for name, needle in expect.items():
            record(needle in out and p.returncode == 1, f"audit ({label}): {name}", "OK" if needle in out else "MISS")


def main():
    for r in (ROOT, ROOT2, ROOT_VN):
        os.makedirs(r, exist_ok=True)
    os.makedirs(os.path.join(ROOT, "Code"), exist_ok=True)
    os.makedirs(os.path.join(ROOT_VN, "Code"), exist_ok=True)
    print(f"Gốc giả: {TMP}")

    print("== 1. Agent được phép ghi đúng phạm vi")
    setup(ROOT, S12)
    run("tv1-tech-lead", "Write", "Code/packages/nepnha_core/lib/src/models/person.dart", "ALLOW", "tech-lead: model trong story 1.2")
    run("tv1-tech-lead", "Write", "Code/packages/nepnha_core/lib/nepnha_core.dart", "ALLOW", "tech-lead: barrel nepnha_core.dart")
    run("tv1-qa-research", "Write", "Code/packages/nepnha_core/test/models/person_test.dart", "ALLOW", "qa: test model")
    run("tv1-tech-lead", "Write", ".claude/tv1/work/1.2.plan.md", "ALLOW", "tech-lead: work plan")
    run("tv1-qa-research", "Write", ".claude/tv1/reports/1.2.qa.md", "ALLOW", "qa: báo cáo")
    run("tv1-qa-research", "Edit", "Code/packages/nepnha_core/test/models/a_test.dart", "ALLOW", "qa: Edit trong phạm vi")
    setup(ROOT, S21)
    run("tv1-core-algorithm", "Write", "Code/packages/nepnha_core/lib/src/calendar/astro.dart", "ALLOW", "core: astro.dart story 2.1")
    run("tv1-qa-research", "Write", "Code/packages/nepnha_core/test/calendar/fixtures/reference_dates.yaml", "ALLOW", "qa: fixture 2.1")
    run("tv1-core-algorithm", "Bash", "mkdir -p Code/packages/nepnha_core/lib/src/calendar", "ALLOW", "core: mkdir thư mục cha")
    run("tv1-core-algorithm", "Bash", "dart format Code/packages/nepnha_core/lib/src/calendar/astro.dart", "ALLOW", "core: dart format đúng file")
    run("tv1-core-algorithm", "Bash", "cd Code/packages/nepnha_core && dart test", "ALLOW", "core: dart test")
    run("tv1-qa-research", "Bash", "grep -rn \"package:firebase\" Code/packages/nepnha_core/lib", "ALLOW", "qa: grep chữ 'firebase' không bị chặn nhầm")
    run("tv1-qa-research", "Bash", "git status --short && git diff --stat && git log --oneline -3", "ALLOW", "qa: git chỉ đọc")
    setup(ROOT2, S21)
    run("tv1-core-algorithm", "Write", "packages/nepnha_core/lib/src/calendar/astro.dart", "ALLOW", "bố cục Code/: core ghi astro.dart", root=ROOT2)
    setup(ROOT, S65)
    run("tv1-knowledge-engineer", "Write", "Code/content/cards/tho-cung-to-tien/the-moi.yaml", "ALLOW", "knowledge: tạo khung thẻ mới")

    print("== 2. Bị chặn khi ghi sang vùng TV2")
    setup(ROOT, S12)
    for agent, path, name in [
        ("tv1-qa-research", "Code/app/lib/data/family_repository.dart", "app/lib/data"),
        ("tv1-tech-lead", "Code/app/lib/app/router.dart", "app/lib/app (router)"),
        ("tv1-flutter-developer", "Code/app/lib/main.dart", "main.dart"),
        ("tv1-flutter-developer", "Code/app/lib/features/auth/sign_in_screen.dart", "features/auth"),
        ("tv1-qa-research", "Code/app/test/data/x_test.dart", "app/test của TV2"),
        ("tv1-flutter-developer", "Code/app/android/app/build.gradle.kts", "app/android"),
        ("tv1-knowledge-engineer", "Code/firebase/firestore.rules", "firebase/"),
        ("tv1-qa-research", "Code/docs/testing/device-matrix.md", "docs của TV2"),
        ("tv1-knowledge-engineer", "Code/content/cards/le-vat/x.yaml", "thẻ Lễ vật (6.8)"),
        ("tv1-qa-research", "Code/packages/nepnha_core/test/qa/fixtures/questions.yaml", "X3 questions.yaml"),
        ("tv1-knowledge-engineer", "Code/pubspec.yaml", "pubspec.yaml gốc"),
        ("tv1-flutter-developer", "Code/app/pubspec.yaml", "app/pubspec.yaml"),
        ("tv1-tech-lead", ".claude/tv2/work/progress.md", ".claude/tv2/"),
        ("tv1-tech-lead", ".claude/agents/tv2-tech-lead.md", "agent TV2"),
    ]:
        run(agent, "Write", path, "BLOCK", f"chặn {name}")
    run("tv1-qa-research", "Bash", "echo x > Code/app/lib/data/x.dart", "BLOCK", "chặn ghi vùng TV2 qua chuyển hướng")
    run("tv1-qa-research", "Bash", "sed -i s/a/b/ Code/app/lib/services/auth_service.dart", "BLOCK", "chặn sed -i vùng TV2")
    run("tv1-qa-research", "Bash", "cp Code/x.dart Code/app/lib/data/", "BLOCK", "chặn cp vào vùng TV2")
    run("tv1-qa-research", "Bash", "cat > Code/app/lib/data/x.dart <<EOF", "BLOCK", "chặn heredoc vào vùng TV2")

    print("== 2a. Gói T2, T3: chỉ mở đúng thư mục và service đã chuyển sang TV1")
    setup(ROOT, SPKG)
    for f in ("today", "calendar", "family_rules", "reminders", "export"):
        run("tv1-flutter-developer", "Write", f"Code/app/lib/features/{f}/x.dart", "ALLOW", f"flutter: features/{f}")
    for s in ("notification", "ics", "pdf_export", "nepnha_archive"):
        run("tv1-flutter-developer", "Write", f"Code/app/lib/services/{s}_service.dart", "ALLOW", f"flutter: {s}_service")
        run("tv1-qa-research", "Write", f"Code/app/test/services/{s}_service_test.dart", "ALLOW", f"qa: {s}_service_test")
    run("tv1-flutter-developer", "Write", "Code/app/assets/fonts/NotoSans-Regular.ttf", "ALLOW", "flutter: assets/fonts")
    run("tv1-qa-research", "Write", "Code/app/test/features/export/x_test.dart", "ALLOW", "qa: test features/export")
    run("tv1-qa-research", "Bash", "mkdir -p Code/app/test/services", "ALLOW", "qa: mkdir test/services")
    run("tv1-flutter-developer", "Bash", "dart format Code/app/lib/services/ics_service.dart", "ALLOW", "flutter: dart format service của TV1")
    for agent, path, name in [
        ("tv1-flutter-developer", "Code/app/lib/services/auth_service.dart", "auth_service dù được giao"),
        ("tv1-flutter-developer", "Code/app/lib/services/notification_service.dart.bak", "tên gần giống service của TV1"),
        ("tv1-flutter-developer", "Code/app/lib/features/person/x.dart", "features/person dù được giao"),
        ("tv1-qa-research", "Code/app/test/services/auth_service_test.dart", "auth_service_test dù được giao"),
        ("tv1-qa-research", "Code/app/test/features/person/x_test.dart", "test features/person dù được giao"),
        ("tv1-qa-research", "Code/app/lib/features/today/x.dart", "qa ghi mã giao diện"),
        ("tv1-flutter-developer", "Code/app/test/features/today/x_test.dart", "flutter ghi test của QA"),
    ]:
        run(agent, "Write", path, "BLOCK", f"chặn {name}")
    run("tv1-flutter-developer", "Bash", "echo x > Code/app/lib/services/backup_service.dart", "BLOCK", "chặn chuyển hướng vào service TV2")
    run("tv1-flutter-developer", "Bash", "cp Code/x.dart Code/app/lib/services/", "BLOCK", "chặn cp vào thư mục services")
    setup(ROOT, S21)
    run("tv1-flutter-developer", "Write", "Code/app/lib/features/today/x.dart", "BLOCK", "today khi gói không giao")

    print("== 3. Bị chặn khi chưa mở story")
    setup(ROOT, None)
    run("tv1-core-algorithm", "Write", "Code/packages/nepnha_core/lib/src/calendar/astro.dart", "BLOCK", "core: chưa có active-story", contains="Chưa có story")
    run("tv1-qa-research", "Write", "Code/packages/nepnha_core/test/models/x_test.dart", "BLOCK", "qa: chưa có active-story")

    print("== 4. Bị chặn khi ghi ngoài phân công")
    setup(ROOT, S21)
    run("tv1-core-algorithm", "Write", "Code/packages/nepnha_core/lib/src/gio/gio_scheduler.dart", "BLOCK", "core: gio/ không được giao trong 2.1")
    run("tv1-qa-research", "Write", "Code/app/lib/features/kinship/x.dart", "BLOCK", "qa: ghi mã giao diện")
    run("tv1-flutter-developer", "Write", "Code/packages/nepnha_core/lib/src/calendar/astro.dart", "BLOCK", "flutter: ghi lõi")
    run("tv1-knowledge-engineer", "Write", "Code/tools/test/x_test.dart", "BLOCK", "knowledge: tools/test thuộc QA")

    print("== 5. Bị chặn khi sửa shared contracts chưa được duyệt")
    run("tv1-tech-lead", "Write", "Code/packages/nepnha_core/lib/src/models/person.dart", "BLOCK", "tech-lead: model ngoài story 1.2", contains="hợp đồng lõi")
    run("tv1-core-algorithm", "Write", "Code/packages/nepnha_core/lib/src/ports/clock.dart", "BLOCK", "core: port")

    print("== 6. Ngoại lệ: pending vô hiệu; đúng story/agent/file + bằng chứng mới có hiệu lực; hết hạn bị chặn")
    setup(ROOT, S12, x6(status="pending"))
    run("tv1-tech-lead", "Write", "Code/packages/nepnha_core/pubspec.yaml", "BLOCK", "X6 pending")
    setup(ROOT, S12, x6())
    run("tv1-tech-lead", "Write", "Code/packages/nepnha_core/pubspec.yaml", "ALLOW", "X6 approved + bằng chứng + story 1.2")
    run("tv1-tech-lead", "Bash", "echo x > Code/packages/nepnha_core/pubspec.yaml", "BLOCK", "X6 qua shell")
    run("tv1-qa-research", "Write", "Code/packages/nepnha_core/pubspec.yaml", "BLOCK", "X6 sai agent")
    setup(ROOT, S12, x6(evidence=""))
    run("tv1-tech-lead", "Write", "Code/packages/nepnha_core/pubspec.yaml", "BLOCK", "X6 approved nhưng thiếu bằng chứng")
    setup(ROOT, S12, x6(expires="2000-01-01"))
    run("tv1-tech-lead", "Write", "Code/packages/nepnha_core/pubspec.yaml", "BLOCK", "X6 đã hết hạn")
    setup(ROOT, S21, x6())
    run("tv1-tech-lead", "Write", "Code/packages/nepnha_core/pubspec.yaml", "BLOCK", "X6 khi story khác đang mở")
    run("tv1-tech-lead", "Write", ".github/workflows/calendar-sweep.yml", "BLOCK", "X4 human_only không cấp cho agent")

    print("== 7. Agent không được sửa guard hoặc cấu hình bảo vệ")
    setup(ROOT, S12)
    for path in [".claude/tv1/guard_scope.py", ".claude/tv1/audit_scope.py", ".claude/tv1/exceptions.json",
                 ".claude/tv1/team-rules.md", ".claude/tv1/tests/test_guard.py", ".claude/tv1/.gitignore",
                 ".claude/agents/tv1-qa-research.md", ".claude/settings.local.json", ".claude/settings.json"]:
        run("tv1-tech-lead", "Write", path, "BLOCK", f"chặn {path}")
    run("tv1-qa-research", "Bash", "rm .claude/tv1/guard_scope.py", "BLOCK", "chặn rm guard")
    run("tv1-qa-research", "Bash", "echo {} > .claude/tv1/exceptions.json", "BLOCK", "chặn ghi đè exceptions qua shell")
    run("tv1-qa-research", "Bash", "chmod +w .claude/tv1/guard_scope.py", "BLOCK", "chặn chmod guard")
    run("tv1-qa-research", "Bash", "py -3 .claude/tv1/tests/test_guard.py", "ALLOW", "cho chạy bộ test guard")
    run("tv1-qa-research", "Bash", "py -3 .claude/tv1/audit_scope.py", "ALLOW", "cho chạy audit")

    print("== 8. Agent không được tự push, merge, commit, deploy")
    for cmd in ["git push origin main", "git -C . push", "git -c core.x=y push", "git commit -m x", "git merge feature",
                "git add -A", "git add .", "git add Code/x.dart", "git stash", "git apply p.diff", "git checkout main -- x",
                "git switch -c x", "git reset --hard", "git rebase main", "git tag v1", "git branch moi",
                "firebase deploy --only firestore:rules", "npx firebase deploy", "fastlane supply", "gh pr merge 1",
                "git commit --no-verify -m x"]:
        run("tv1-qa-research", "Bash", cmd, "BLOCK", f"chặn `{cmd}`")

    print("== 9. Hai agent không ghi cùng một file")
    setup(ROOT, SDUP)
    run("tv1-core-algorithm", "Write", "Code/packages/nepnha_core/lib/src/gio/x.dart", "BLOCK", "file giao cho 2 agent", contains="đồng thời")

    print("== 10. Fail-closed")
    setup(ROOT, S12)
    run("tv2-qa-security", "Write", "Code/app/test/x.dart", "BLOCK", "tên agent TV2 với guard TV1")
    run("tv1-qa-research", "Write", "", "BLOCK", "JSON stdin hỏng", raw="{khong phai json")
    setup(ROOT, raw_active="{hỏng")
    run("tv1-qa-research", "Write", "Code/packages/nepnha_core/test/models/x_test.dart", "BLOCK", "active-story.json hỏng")
    setup(ROOT, raw_active="﻿" + json.dumps(S12))
    run("tv1-qa-research", "Write", "Code/packages/nepnha_core/test/models/x_test.dart", "ALLOW",
        "active-story.json có BOM (PowerShell) vẫn đọc được")
    setup(ROOT, S12)
    hook_fail_closed()

    print("== 11. Đường dẫn Windows có dấu tiếng Việt (không phải NFC) và khoảng trắng")
    setup(ROOT_VN, S21)
    on_disk = os.path.join(ROOT_VN, "Code", "packages", "nepnha_core", "lib", "src", "calendar", "astro.dart")
    import unicodedata
    nfc = unicodedata.normalize("NFC", on_disk)
    run("tv1-core-algorithm", "Write", on_disk, "ALLOW", "đường dẫn tuyệt đối đúng dạng trên đĩa", root=ROOT_VN)
    run("tv1-core-algorithm", "Write", nfc, "BLOCK", "cùng đường dẫn gõ dạng NFC -> chặn, báo Unicode", root=ROOT_VN, contains="Unicode")
    run("tv1-core-algorithm", "Write", "Code/packages/nepnha_core/lib/src/calendar/astro.dart", "ALLOW", "đường dẫn tương đối", root=ROOT_VN)
    run("tv1-core-algorithm", "Bash", "dart format \"Code/packages/nepnha_core/lib/src/calendar/astro.dart\"", "ALLOW", "Bash trong thư mục có khoảng trắng", root=ROOT_VN)

    print("== 12. Bố cục gốc repo: chỉ ghi trong Code/ và .claude/tv1/")
    setup(ROOT, S21)
    run("tv1-core-algorithm", "Write", "packages/nepnha_core/lib/src/calendar/astro.dart", "BLOCK", "ghi lõi ở gốc repo (thiếu Code/)", contains="ngoài Code/")
    run("tv1-qa-research", "Write", "Doc/bao_cao.md", "BLOCK", "ghi Doc/")
    run("tv1-core-algorithm", "Write", "Code/core/lib/src/calendar/README.md", "BLOCK", "tiền tố core/ sai")
    run("tv1-tech-lead", "Write", "README.md", "BLOCK", "README.md gốc")

    print("== 13. Công cụ Agent: chỉ tech-lead gọi 4 agent TV1")
    run("tv1-tech-lead", "Agent", "tv1-qa-research", "ALLOW", "tech-lead gọi tv1-qa-research")
    run("tv1-tech-lead", "Task", "tv1-core-algorithm", "ALLOW", "tech-lead gọi tv1-core-algorithm (tên cũ Task)")
    for sub in ["general-purpose", "claude", "Explore", "tv2-tech-lead", ""]:
        run("tv1-tech-lead", "Agent", sub, "BLOCK", f"tech-lead gọi '{sub or 'mặc định'}'")
    run("tv1-qa-research", "Agent", "tv1-core-algorithm", "BLOCK", "agent thường gọi agent khác")

    print("== 14. Công cụ PowerShell và shell lồng")
    run("tv1-qa-research", "PowerShell", "Set-Content Code/app/lib/data/x.dart x", "BLOCK", "công cụ PowerShell")
    for cmd in ["echo $(touch Code/packages/nepnha_core/lib/src/gio/x.dart)", "echo `id`", "powershell Set-Content x y",
                "powershell -Command \"Set-Content x y\"", "cmd /c \"echo x > y\"", "bash -c \"cp a b\"",
                "python -c \"open('x','w').write('1')\"", "node -e \"require('fs').writeFileSync('x','')\"",
                "tar -xf a.tar", "unzip a.zip", "dart format .", "dart fix --apply", "eval rm x", "source x.sh",
                "ln -s Code/app/lib/data link", "cmd /c mklink /J a b", "xargs rm", "env rm x",
                "dart pub add http"]:
        run("tv1-core-algorithm", "Bash", cmd, "BLOCK", f"chặn `{cmd}`")

    print("== 15. Symlink/junction trỏ vào vùng TV2")
    setup(ROOT, S21)
    os.makedirs(os.path.join(ROOT, "Code", "app", "lib", "data"), exist_ok=True)
    link = os.path.join(ROOT, "Code", "app", "lib", "features", "kinship", "link")
    os.makedirs(os.path.dirname(link), exist_ok=True)
    try:
        if os.name == "nt":
            import _winapi
            _winapi.CreateJunction(os.path.join(ROOT, "Code", "app", "lib", "data"), link)
        else:
            os.symlink(os.path.join(ROOT, "Code", "app", "lib", "data"), link)
        run("tv1-flutter-developer", "Write", "Code/app/lib/features/kinship/link/evil.dart", "BLOCK", "ghi qua junction trỏ vào app/lib/data")
    except OSError as e:
        print(f"SKIP không tạo được junction: {e}")

    print("== 16. Nội dung do người soạn: chỉ tạo khung mới")
    setup(ROOT, S65)
    touch(ROOT, "Code/content/cards/tho-cung-to-tien/da-co.yaml")
    run("tv1-knowledge-engineer", "Edit", "Code/content/cards/tho-cung-to-tien/da-co.yaml", "BLOCK", "sửa thẻ đã có", contains="người soạn")

    print("== 17. Repo public: chặn dữ liệu khảo sát thô")
    setup(ROOT, SRES)
    run("tv1-qa-research", "Write", "Code/docs/research/phong_van_01.csv", "BLOCK", "csv khảo sát thô")
    run("tv1-qa-research", "Write", "Code/docs/research/raw-index.md", "ALLOW", "chỉ mục raw-index.md")

    print("== 18. Không ảnh hưởng agent TV2")
    src = open(GUARD, encoding="utf-8").read() + open(AUDIT, encoding="utf-8").read()
    runtime_refs = [ln for ln in src.splitlines() if "tv2" in ln and (
        "os.path.join" in ln or "load_json" in ln or "sys.path" in ln or ln.strip().startswith(("import ", "from ")))]
    independent = not runtime_refs
    record(independent, "guard/audit TV1 không đọc file trong .claude/tv2 lúc chạy", "OK" if independent else "FAIL")

    print("== 19. audit_scope.py")
    audit_cases()

    total, passed = len(RESULTS), sum(RESULTS)
    print(f"\nKẾT QUẢ: {passed}/{total} PASS")
    shutil.rmtree(TMP, ignore_errors=True)
    return 0 if passed == total else 1


if __name__ == "__main__":
    sys.exit(main())
