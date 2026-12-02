#!/usr/bin/env python3
"""
Bộ kiểm thử ĐƠN VỊ cho guard_scope.py (chạy script thật qua subprocess, gốc repo giả trong thư mục tạm).
Chạy:  python .claude/tv2/tests/test_guard.py
Không thay thế kiểm thử TÍCH HỢP (agent thật gọi Write/Edit/Bash) — xem integration-checklist.md.
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True  # không sinh __pycache__ trong .claude/tv2 (QA P3)
GUARD = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "guard_scope.py")
ROOT = tempfile.mkdtemp(prefix="tv2guard_")
RESULTS = []


def setup(active=None, exceptions=None):
    shutil.rmtree(os.path.join(ROOT, ".claude"), ignore_errors=True)
    os.makedirs(os.path.join(ROOT, ".claude", "tv2", "work"), exist_ok=True)
    if active is not None:
        with open(os.path.join(ROOT, ".claude", "tv2", "work", "active-story.json"), "w", encoding="utf-8") as f:
            json.dump(active, f)
    if exceptions is not None:
        with open(os.path.join(ROOT, ".claude", "tv2", "exceptions.json"), "w", encoding="utf-8") as f:
            json.dump({"exceptions": exceptions}, f)


def run(agent, tool, arg, expect, name, content=None):
    if tool in ("Bash", "PowerShell"):
        inp = {"command": arg}
    else:
        inp = {"file_path": arg if os.path.isabs(arg) else os.path.join(ROOT, arg)}
        if content is not None:
            inp["content"] = content
    payload = json.dumps({"tool_name": tool, "tool_input": inp, "cwd": ROOT})
    env = dict(os.environ, CLAUDE_PROJECT_DIR=ROOT)
    p = subprocess.run([sys.executable, GUARD, agent], input=payload.encode("utf-8"), capture_output=True, env=env)
    got = "ALLOW" if p.returncode == 0 else "BLOCK"
    ok = got == expect
    RESULTS.append(ok)
    msg = p.stderr.decode("utf-8", "replace").strip().replace("[TV2 guard] CHẶN: ", "")[:90]
    print(f"{'PASS' if ok else 'FAIL'} [{got:5}] {name:58} {msg}")


def run_agent(agent, subagent_type, expect, name):
    for tool in ("Agent", "Task"):
        payload = json.dumps({"tool_name": tool, "tool_input": {"subagent_type": subagent_type, "prompt": "x"}, "cwd": ROOT})
        env = dict(os.environ, CLAUDE_PROJECT_DIR=ROOT)
        p = subprocess.run([sys.executable, GUARD, agent], input=payload.encode("utf-8"), capture_output=True, env=env)
        got = "ALLOW" if p.returncode == 0 else "BLOCK"
        ok = got == expect
        RESULTS.append(ok)
        msg = p.stderr.decode("utf-8", "replace").strip().replace("[TV2 guard] CHẶN: ", "")[:90]
        print(f"{'PASS' if ok else 'FAIL'} [{got:5}] {(tool + ': ' + name):58} {msg}")


STORY_11 = {"story": "1.1.monorepo-ci-app-shell", "assignments": {
    "tv2-devops-release": ["pubspec.yaml", "app/pubspec.yaml", "app/android/", ".github/", "packages/nepnha_core/pubspec.yaml"],
    "tv2-flutter-developer": ["app/lib/main.dart", "app/lib/app/", "app/lib/features/kinship/routes.dart",
                          "app/lib/features/customs/routes.dart", "app/lib/features/ritual/routes.dart", "app/lib/features/family_tree/routes.dart"],
    "tv2-qa-security": ["app/test/app/"],
    "tv2-data-backend": []}}
EXC_APPROVED = {
    "X1": {"status": "approved", "tv1_approval_evidence": "test", "story": "1.1", "agent": "tv2-devops-release", "paths": ["packages/nepnha_core/pubspec.yaml"]},
    "X2": {"status": "approved", "tv1_approval_evidence": "test", "story": "1.1", "agent": "tv2-flutter-developer",
           "paths": ["app/lib/features/kinship/routes.dart", "app/lib/features/customs/routes.dart", "app/lib/features/ritual/routes.dart"]},
    "X3": {"status": "approved", "tv1_approval_evidence": "test", "story": "6.2", "agent": "tv2-qa-security", "paths": ["packages/nepnha_core/test/qa/fixtures/questions.yaml"]},
}
STUB = "import 'package:go_router/go_router.dart';\nfinal List<RouteBase> kinshipRoutes = [];\n"

# --- M0 02/12/2026: Clean Architecture 4 layer (ADR-019 PROPOSED) + bảo vệ toàn bộ feature/service TV1 --------------
DATA_7 = ["app/lib/data/" + n + ".dart" for n in (
    "family_repository", "person_repository", "death_date_repository", "recording_repository",
    "family_rules_repository", "reminder_repository", "media_storage")]
ARCH_M1 = {"story": "PKG-D1-ARCH-M1", "assignments": {
    "tv2-data-backend": ["app/lib/domain/repositories/person_repository.dart", "app/lib/domain/repositories/media_storage.dart",
                         "app/lib/domain/entities/stored_reminder.dart", "app/lib/domain/services/media_path_rules.dart"] + DATA_7,
    "tv2-qa-security": ["app/test/architecture/dependency_rules_test.dart"],
    "tv2-flutter-developer": [], "tv2-devops-release": []}}
ARCH_M4 = {"story": "PKG-D1-ARCH-M4", "assignments": {
    "tv2-data-backend": list(DATA_7),
    "tv2-flutter-developer": ["app/lib/app/dependency_injection/person_providers.dart"],
    "tv2-qa-security": ["app/test/architecture/"], "tv2-devops-release": []}}
ARCH_M5 = {"story": "PKG-D1-ARCH-M5", "assignments": {
    "tv2-flutter-developer": ["app/lib/presentation/person/routes.dart", "app/lib/features/person/routes.dart", "app/lib/app/router.dart"],
    "tv2-qa-security": ["app/test/app/router_registry_test.dart", "app/test/presentation/"],
    "tv2-data-backend": [], "tv2-devops-release": []}}
# Giả lập Tech Lead giao NHẦM path của TV1: chỉ GLOBAL_DENY được chặn
ARCH_TV1 = {"story": "PKG-D1-ARCH-TV1", "assignments": {
    "tv2-flutter-developer": ["app/lib/features/today/routes.dart", "app/lib/features/export/routes.dart",
                              "app/lib/features/calendar/routes.dart", "app/lib/features/family_rules/routes.dart",
                              "app/lib/features/reminders/routes.dart", "app/lib/presentation/calendar/routes.dart",
                              "app/lib/features/family_tree/routes.dart"],
    "tv2-data-backend": ["app/lib/services/notification_service.dart", "app/lib/services/ics_service.dart",
                         "app/lib/services/pdf_export_service.dart", "app/lib/services/nepnha_archive_service.dart",
                         "app/lib/services/auth_service.dart"],
    "tv2-qa-security": ["app/test/features/calendar/", "app/test/features/reminders/", "app/test/services/ics_service_test.dart",
                        "app/test/features/family_tree/"],
    "tv2-devops-release": []}}
# (tác tử, công cụ, đối số, kỳ vọng, tên ca)
ARCH_CASES = [
    ("M1", ARCH_M1, [
        ("tv2-data-backend", "Write", "app/lib/domain/repositories/person_repository.dart", "ALLOW", "M1 data-backend: domain/repositories được giao"),
        ("tv2-data-backend", "Write", "app/lib/domain/entities/stored_reminder.dart", "ALLOW", "M1 data-backend: domain/entities được giao"),
        ("tv2-data-backend", "Write", "app/lib/domain/services/media_path_rules.dart", "ALLOW", "M1 data-backend: domain/services được giao"),
        ("tv2-data-backend", "Write", "app/lib/data/person_repository.dart", "ALLOW", "M1 data-backend: file compat export được giao"),
        ("tv2-data-backend", "Write", "Code/app/lib/domain/repositories/media_storage.dart", "ALLOW", "M1 data-backend: tiền tố Code/"),
        ("tv2-data-backend", "Write", "APP/LIB/DOMAIN/REPOSITORIES/PERSON_REPOSITORY.DART", "ALLOW", "M1 chuẩn hóa chữ hoa đường dẫn"),
        ("tv2-data-backend", "Write", "app/lib/domain/repositories/reminder_repository.dart", "BLOCK", "M1: trong role nhưng chưa được giao"),
        ("tv2-data-backend", "Write", "app/lib/domain/usecases/add_relative.dart", "BLOCK", "M1: domain/usecases ngoài trần role"),
        ("tv2-data-backend", "Write", "app/lib/infrastructure/storage/in_memory_media_storage.dart", "BLOCK", "M1: infrastructure chưa giao (M3)"),
        ("tv2-data-backend", "Write", "app/lib/infrastructure/firebase/auth_adapter.dart", "BLOCK", "infrastructure/firebase ngoài trần role (D3)"),
        ("tv2-data-backend", "Write", "app/lib/presentation/person/routes.dart", "BLOCK", "data-backend ghi presentation"),
        ("tv2-data-backend", "Write", "app/lib/app/dependency_injection/person_providers.dart", "BLOCK", "data-backend ghi DI"),
        ("tv2-data-backend", "Write", "app/test/architecture/dependency_rules_test.dart", "BLOCK", "data-backend ghi test của QA"),
        ("tv2-data-backend", "Write", "app/lib/presentation/customs/screens/x.dart", "BLOCK", "presentation/customs của TV1"),
        ("tv2-data-backend", "Write", "app/lib/domain/repositories/../../../../packages/nepnha_core/lib/a.dart", "BLOCK", "../ thoát domain vào lõi TV1"),
        ("tv2-qa-security", "Write", "app/test/architecture/dependency_rules_test.dart", "ALLOW", "M1 QA: test kiến trúc được giao"),
        ("tv2-qa-security", "Write", "app/test/architecture/other_test.dart", "BLOCK", "M1 QA: test chưa được giao"),
        ("tv2-qa-security", "Write", "app/lib/domain/repositories/person_repository.dart", "BLOCK", "QA ghi mã sản phẩm domain"),
        ("tv2-flutter-developer", "Write", "app/lib/domain/repositories/person_repository.dart", "BLOCK", "flutter-dev ghi domain"),
        ("tv2-flutter-developer", "Write", "app/lib/infrastructure/storage/x.dart", "BLOCK", "flutter-dev ghi infrastructure"),
        ("tv2-flutter-developer", "Write", "app/lib/data/person_repository.dart", "BLOCK", "flutter-dev ghi data"),
        ("tv2-flutter-developer", "Write", "app/lib/presentation/person/routes.dart", "BLOCK", "M1: presentation trong role nhưng chưa giao"),
        ("tv2-flutter-developer", "Write", "app/lib/presentation/kinship/routes.dart", "BLOCK", "flutter-dev ghi presentation/kinship (TV1)"),
        ("tv2-flutter-developer", "Write", "app/lib/presentation/today/routes.dart", "BLOCK", "presentation/today (TV1)"),
        ("tv2-data-backend", "Bash", "mkdir app/lib/domain/entities", "ALLOW", "M1 mkdir thư mục domain được giao"),
        ("tv2-data-backend", "Bash", "mv app/lib/data/person_repository.dart app/lib/domain/repositories/person_repository.dart", "ALLOW", "M1 mv giữa hai path đều được giao"),
        ("tv2-data-backend", "Bash", "dart format app/lib/domain/repositories/person_repository.dart", "ALLOW", "M1 dart format đúng file được giao"),
        ("tv2-data-backend", "Bash", "cat app/lib/presentation/customs/x.dart", "ALLOW", "đọc presentation/customs vẫn được"),
        ("tv2-data-backend", "Bash", "grep -rn Result app/lib/presentation/kinship", "ALLOW", "grep presentation/kinship vẫn được"),
        ("tv2-data-backend", "Bash", "mkdir app/lib/domain/usecases", "BLOCK", "M1 mkdir domain/usecases ngoài trần role"),
        ("tv2-data-backend", "Bash", "echo x > app/lib/presentation/customs/a.dart", "BLOCK", "redirect vào presentation/customs"),
        ("tv2-data-backend", "Bash", "rm app/lib/data/person_repository.g.dart", "BLOCK", "M1 rm file sinh chưa được giao"),
        ("tv2-data-backend", "Bash", "dart format app/lib/domain", "BLOCK", "M1 dart format cả thư mục domain"),
    ]),
    ("M4", ARCH_M4, [
        ("tv2-flutter-developer", "Write", "app/lib/app/dependency_injection/person_providers.dart", "ALLOW", "M4 flutter-dev: file DI được giao"),
        ("tv2-flutter-developer", "Write", "app/lib/app/dependency_injection/family_data_providers.dart", "BLOCK", "M4 flutter-dev: file DI chưa giao"),
        ("tv2-flutter-developer", "Write", "app/lib/data/person_repository.dart", "BLOCK", "M4 flutter-dev ghi compat export của data-backend"),
        ("tv2-data-backend", "Write", "app/lib/data/person_repository.dart", "ALLOW", "M4 data-backend: compat export được giao"),
        ("tv2-data-backend", "Write", "app/lib/app/dependency_injection/person_providers.dart", "BLOCK", "M4 data-backend ghi DI"),
        ("tv2-flutter-developer", "Bash", "dart run build_runner build --delete-conflicting-outputs", "ALLOW", "M4 build_runner (file sinh do audit bắt)"),
    ]),
    ("M5", ARCH_M5, [
        ("tv2-flutter-developer", "Write", "app/lib/presentation/person/routes.dart", "ALLOW", "M5 flutter-dev: routes feature TV2 được giao"),
        ("tv2-flutter-developer", "Write", "app/lib/app/router.dart", "ALLOW", "M5 flutter-dev: router.dart được giao"),
        ("tv2-flutter-developer", "Write", "app/lib/features/person/routes.dart", "ALLOW", "M5 flutter-dev: file cũ được giao (để xóa/dời)"),
        ("tv2-flutter-developer", "Write", "app/lib/presentation/auth/routes.dart", "BLOCK", "M5: feature TV2 trong role nhưng chưa giao"),
        ("tv2-flutter-developer", "Write", "app/lib/presentation/today/routes.dart", "BLOCK", "M5: today của TV1"),
        ("tv2-flutter-developer", "Write", "app/lib/presentation/kinship/routes.dart", "BLOCK", "M5: kinship của TV1"),
        ("tv2-flutter-developer", "Write", "app/lib/features/kinship/routes.dart", "BLOCK", "M5: features/kinship của TV1 (X2 không áp dụng)"),
        ("tv2-qa-security", "Write", "app/test/app/router_registry_test.dart", "ALLOW", "M5 QA: đổi import router_registry_test"),
        ("tv2-qa-security", "Write", "app/test/presentation/person/x_test.dart", "ALLOW", "M5 QA: test presentation feature TV2"),
        ("tv2-qa-security", "Write", "app/test/presentation/kinship/x_test.dart", "BLOCK", "M5 QA: test presentation/kinship (TV1) dù đã giao nhầm"),
        ("tv2-qa-security", "Write", "app/lib/app/router.dart", "BLOCK", "M5 QA ghi router.dart"),
        ("tv2-flutter-developer", "Bash", "mv app/lib/features/person/routes.dart app/lib/presentation/person/routes.dart", "ALLOW", "M5 mv routes feature TV2"),
        ("tv2-flutter-developer", "Bash", "mv app/lib/features/kinship/routes.dart app/lib/presentation/kinship/routes.dart", "BLOCK", "M5 mv routes TV1"),
        ("tv2-flutter-developer", "Bash", "mv app/lib/features/person/routes.dart app/lib/presentation/customs/routes.dart", "BLOCK", "M5 mv sang presentation/customs"),
        ("tv2-flutter-developer", "Bash", "rm app/lib/features/today/routes.dart", "BLOCK", "M5 rm feature TV1 today"),
    ]),
    ("TV1", ARCH_TV1, [
        ("tv2-flutter-developer", "Write", "app/lib/features/today/routes.dart", "BLOCK", "TV1: features/today dù được giao nhầm"),
        ("tv2-flutter-developer", "Write", "app/lib/features/export/routes.dart", "BLOCK", "TV1: features/export"),
        ("tv2-flutter-developer", "Write", "app/lib/features/calendar/routes.dart", "BLOCK", "TV1: features/calendar"),
        ("tv2-flutter-developer", "Write", "app/lib/features/family_rules/routes.dart", "BLOCK", "TV1: features/family_rules"),
        ("tv2-flutter-developer", "Write", "app/lib/features/reminders/routes.dart", "BLOCK", "TV1: features/reminders"),
        ("tv2-flutter-developer", "Write", "app/lib/presentation/calendar/routes.dart", "BLOCK", "TV1: presentation/calendar"),
        ("tv2-flutter-developer", "Write", "app/lib/features/family_tree/routes.dart", "ALLOW", "TV2: features/family_tree vẫn được"),
        ("tv2-data-backend", "Write", "app/lib/services/notification_service.dart", "BLOCK", "TV1: notification_service"),
        ("tv2-data-backend", "Write", "app/lib/services/ics_service.dart", "BLOCK", "TV1: ics_service"),
        ("tv2-data-backend", "Write", "app/lib/services/pdf_export_service.dart", "BLOCK", "TV1: pdf_export_service"),
        ("tv2-data-backend", "Write", "app/lib/services/nepnha_archive_service.dart", "BLOCK", "TV1: nepnha_archive_service"),
        ("tv2-data-backend", "Write", "app/lib/services/auth_service.dart", "ALLOW", "TV2: auth_service vẫn được"),
        ("tv2-qa-security", "Write", "app/test/features/calendar/x_test.dart", "BLOCK", "TV1: test features/calendar"),
        ("tv2-qa-security", "Write", "app/test/features/reminders/x_test.dart", "BLOCK", "TV1: test features/reminders"),
        ("tv2-qa-security", "Write", "app/test/services/ics_service_test.dart", "BLOCK", "TV1: test ics_service"),
        ("tv2-qa-security", "Write", "app/test/features/family_tree/x_test.dart", "ALLOW", "TV2: test features/family_tree vẫn được"),
        ("tv2-data-backend", "Bash", "echo x > app/lib/services/ics_service.dart", "BLOCK", "TV1: redirect vào ics_service"),
        ("tv2-data-backend", "Bash", "cat app/lib/services/ics_service.dart", "ALLOW", "TV1: đọc service vẫn được"),
        ("tv2-flutter-developer", "Bash", "rm app/lib/features/today/routes.dart", "BLOCK", "TV1: rm features/today"),
        ("tv2-qa-security", "Bash", "flutter test app/test/features/calendar", "ALLOW", "TV1: chạy test chỉ đọc vẫn được"),
    ]),
]


def fail_closed_and_audit_arch():
    """Fail-closed (tên agent sai, stdin rác, active-story hỏng) + audit_scope với đường dẫn canonical/rename/TV1."""
    env = dict(os.environ, CLAUDE_PROJECT_DIR=ROOT)
    setup(ARCH_M1)
    for name, argv, stdin in [
        ("fail-closed: tên agent không hợp lệ", ["tv2-khong-ton-tai"],
         json.dumps({"tool_name": "Write", "tool_input": {"file_path": os.path.join(ROOT, "app/lib/domain/repositories/person_repository.dart")}, "cwd": ROOT})),
        ("fail-closed: stdin không phải JSON", ["tv2-data-backend"], "đây không phải JSON {{{"),
    ]:
        p = subprocess.run([sys.executable, GUARD, *argv], input=stdin.encode("utf-8"), capture_output=True, env=env)
        ok = p.returncode == 2
        RESULTS.append(ok)
        print(f"{'PASS' if ok else 'FAIL'} [{'BLOCK' if p.returncode == 2 else 'ALLOW':5}] {name}")
    setup()
    with open(os.path.join(ROOT, ".claude", "tv2", "work", "active-story.json"), "w", encoding="utf-8") as f:
        f.write("{ hỏng, không phải JSON")
    run("tv2-data-backend", "Write", "app/lib/domain/repositories/person_repository.dart", "BLOCK", "fail-closed: active-story.json hỏng")

    audit = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audit_scope.py")
    r = tempfile.mkdtemp(prefix="tv2audit_arch_")
    try:
        def git(*a):
            subprocess.run(["git", "-C", r, "-c", "user.name=t", "-c", "user.email=t@example.invalid", *a],
                           capture_output=True, check=True)

        def put(rel, text=None, ts=None):
            p = os.path.join(r, *rel.split("/"))
            os.makedirs(os.path.dirname(p), exist_ok=True)
            with open(p, "w", encoding="utf-8") as f:
                f.write((text or "nội dung riêng của " + rel) + "\n" * 5)
            if ts:
                os.utime(p, (ts, ts))

        git("init", "-q")
        for rel in ("app/lib/data/person_repository.dart", "app/lib/features/person/routes.dart",
                    "app/lib/features/today/routes.dart", "app/lib/services/notification_service.dart", "packages/nepnha_core/core.txt"):
            put(rel)
        git("add", "-A")
        git("commit", "-q", "-m", "base")
        os.makedirs(os.path.join(r, ".claude", "tv2", "work"), exist_ok=True)
        act = os.path.join(r, ".claude", "tv2", "work", "active-story.json")
        with open(act, "w", encoding="utf-8") as f:
            json.dump({"story": "TEST-AUDIT-ARCH", "assignments": {
                "tv2-data-backend": ["app/lib/data/person_repository.dart", "app/lib/domain/repositories/person_repository.dart"],
                "tv2-flutter-developer": ["app/lib/presentation/person/routes.dart", "app/lib/features/person/routes.dart",
                                          "app/lib/app/dependency_injection/person_providers.dart"]}}, f)
        os.utime(act, (2_000_000_000 - 10,) * 2)
        put("app/lib/data/person_repository.dart", "phiên bản compat export", ts=2_000_000_000)                # sửa file được giao
        put("app/lib/domain/repositories/person_repository.dart", ts=2_000_000_000)                           # tạo mới, được giao
        put("app/lib/app/dependency_injection/person_providers.dart", ts=2_000_000_000)                       # DI, được giao
        put("app/lib/presentation/person/routes.dart", ts=2_000_000_000)                                      # đích dời, được giao
        os.remove(os.path.join(r, "app", "lib", "features", "person", "routes.dart"))                         # nguồn dời bị xóa, được giao
        put("app/lib/domain/usecases/x.dart", ts=2_000_000_000)                                               # không ai được giao
        put("app/lib/services/notification_service.dart", "sửa service TV1", ts=2_000_000_000)                # service TV1
        os.makedirs(os.path.join(r, "app", "lib", "presentation", "today"), exist_ok=True)
        git("mv", "app/lib/features/today/routes.dart", "app/lib/presentation/today/routes.dart")             # git mv feature TV1
        os.utime(os.path.join(r, "app", "lib", "presentation", "today", "routes.dart"), (2_000_000_000,) * 2)
        env2 = dict(os.environ, CLAUDE_PROJECT_DIR=r)
        p = subprocess.run([sys.executable, "-B", audit], capture_output=True, env=env2)
        out = p.stdout.decode("utf-8", "replace")
        checks = [
            ("audit canonical: file domain mới được giao", "HỢP LỆ   app/lib/domain/repositories/person_repository.dart (tv2-data-backend)" in out),
            ("audit canonical: compat export đã sửa được giao", "HỢP LỆ   app/lib/data/person_repository.dart (tv2-data-backend)" in out),
            ("audit canonical: DI + presentation được giao",
             "HỢP LỆ   app/lib/app/dependency_injection/person_providers.dart (tv2-flutter-developer)" in out
             and "HỢP LỆ   app/lib/presentation/person/routes.dart (tv2-flutter-developer)" in out),
            ("audit canonical: file nguồn bị xóa khi dời vẫn được xét", "HỢP LỆ   app/lib/features/person/routes.dart (tv2-flutter-developer)" in out),
            ("audit canonical: domain/usecases không được giao -> VI PHẠM", "VI PHẠM  app/lib/domain/usecases/x.dart: không được giao" in out),
            ("audit TV1: service TV1 -> VÙNG CẤM", "VI PHẠM  app/lib/services/notification_service.dart: VÙNG CẤM" in out),
            ("audit TV1: git mv feature TV1 -> VÙNG CẤM cả nguồn lẫn đích",
             "VI PHẠM  app/lib/features/today/routes.dart: VÙNG CẤM" in out and "VI PHẠM  app/lib/presentation/today/routes.dart: VÙNG CẤM" in out),
            ("audit canonical: đếm đúng 9 file, đúng 4 vi phạm, exit 1", "· 9 file thay đổi" in out and "4 vi phạm" in out and p.returncode == 1),
        ]
        for name, ok in checks:
            RESULTS.append(ok)
            print(f"{'PASS' if ok else 'FAIL'} [audit] {name}")
        if not all(ok for _, ok in checks):
            print(out)
    finally:
        shutil.rmtree(r, ignore_errors=True)



def audit_regression():
    audit = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audit_scope.py")
    r = tempfile.mkdtemp(prefix="tv2audit_")
    try:
        def git(*a):
            subprocess.run(["git", "-C", r, "-c", "user.name=t", "-c", "user.email=t@example.invalid", *a],
                           capture_output=True, check=True)

        def put(rel, ts=None):
            p = os.path.join(r, *rel.split("/"))
            os.makedirs(os.path.dirname(p), exist_ok=True)
            with open(p, "w", encoding="utf-8") as f:
                f.write("nội dung riêng của " + rel + "\n" * 5)  # khác nhau để git ghép rename đúng cặp
            if ts:
                os.utime(p, (ts, ts))

        git("init", "-q")
        put("app/test/app/cu.txt")
        put("packages/nepnha_core/core.txt")
        git("add", "-A")
        git("commit", "-q", "-m", "base")
        put("app/test/app/cũ_trước_story.txt", ts=1_000_000_000)  # có trước story -> không được liệt kê
        os.makedirs(os.path.join(r, ".claude", "tv2", "work"), exist_ok=True)
        with open(os.path.join(r, ".claude", "tv2", "work", "active-story.json"), "w", encoding="utf-8") as f:
            json.dump({"story": "TEST-AUDIT", "assignments": {"tv2-qa-security": ["app/test/app/"]}}, f)
        os.utime(os.path.join(r, ".claude", "tv2", "work", "active-story.json"), (2_000_000_000 - 10,) * 2)
        put("app/test/app/kiểm_thử_tiếng_việt.txt", ts=2_000_000_000)
        git("mv", "app/test/app/cu.txt", "app/test/app/mới_đổi_tên.txt")
        os.utime(os.path.join(r, "app", "test", "app", "mới_đổi_tên.txt"), (2_000_000_000,) * 2)
        git("mv", "packages/nepnha_core/core.txt", "app/test/app/từ_lõi.txt")  # rename RA KHỎI vùng cấm
        os.utime(os.path.join(r, "app", "test", "app", "từ_lõi.txt"), (2_000_000_000,) * 2)
        env = dict(os.environ, CLAUDE_PROJECT_DIR=r)
        p = subprocess.run([sys.executable, "-B", audit], capture_output=True, env=env)
        out = p.stdout.decode("utf-8", "replace")
        # Kỳ vọng 5 file: kiểm_thử, mới_đổi_tên + gốc cu.txt, từ_lõi + gốc packages/nepnha_core/core.txt
        checks = [
            ("audit: tên tiếng Việt hiển thị đúng", "HỢP LỆ   app/test/app/kiểm_thử_tiếng_việt.txt (tv2-qa-security)" in out),
            ("audit: rename lấy đúng tên mới + tên gốc", "HỢP LỆ   app/test/app/mới_đổi_tên.txt (tv2-qa-security)" in out
             and "HỢP LỆ   app/test/app/cu.txt (tv2-qa-security)" in out),
            ("audit: không có mã bát phân", "\\3" not in out and "/34" not in out),
            ("audit: lọc mtime — file có trước story bị bỏ, đếm đúng 5", "cũ_trước_story" not in out and "· 5 file thay đổi" in out),
            ("audit: git mv RA KHỎI lõi bị báo VI PHẠM, exit 1",
             "VI PHẠM  packages/nepnha_core/core.txt: VÙNG CẤM" in out and "1 vi phạm" in out and p.returncode == 1),
        ]
        for name, ok in checks:
            RESULTS.append(ok)
            print(f"{'PASS' if ok else 'FAIL'} [audit] {name}")
        if not all(ok for _, ok in checks):
            print(out)
    finally:
        shutil.rmtree(r, ignore_errors=True)


def main():
    try:
        sys.stdout.reconfigure(encoding="utf-8")  # console Windows cp1258/cp1252
    except Exception:
        pass
    print(f"Gốc giả: {ROOT}\n== A. Chưa mở story")
    setup()
    run("tv2-flutter-developer", "Write", "app/lib/features/today/ui/a.dart", "BLOCK", "ghi mã khi chưa có active-story")
    run("tv2-tech-lead", "Write", ".claude/tv2/work/1.1.plan.md", "ALLOW", "tv2-tech-lead ghi work plan")
    run("tv2-devops-release", "Bash", "echo hi > README.md", "BLOCK", "bash redirect khi chưa có story")

    print("== B. Story 1.1, ngoại lệ PENDING")
    setup(STORY_11, {k: dict(v, status="pending") for k, v in EXC_APPROVED.items()})
    run("tv2-devops-release", "Write", "app/android/app/build.gradle.kts", "ALLOW", "devops ghi file được giao")
    run("tv2-devops-release", "Write", "packages/nepnha_core/pubspec.yaml", "BLOCK", "X1 pending -> chặn")
    run("tv2-flutter-developer", "Write", "app/lib/features/kinship/routes.dart", "BLOCK", "X2 pending -> chặn", STUB)
    run("tv2-flutter-developer", "Write", "app/lib/features/family_tree/routes.dart", "ALLOW", "stub tính năng TV2")
    run("tv2-flutter-developer", "Write", "app/lib/features/person/ui/p.dart", "BLOCK", "ngoài phần được giao")
    run("tv2-flutter-developer", "Write", "app/test/app/smoke_test.dart", "BLOCK", "dev ghi test của QA")
    run("tv2-qa-security", "Write", "app/test/app/smoke_test.dart", "ALLOW", "QA ghi test được giao")
    run("tv2-qa-security", "Write", "app/lib/app/theme.dart", "BLOCK", "QA ghi mã sản phẩm")
    run("tv2-data-backend", "Write", "packages/nepnha_core/lib/src/models/person.dart", "BLOCK", "shared contract models/")
    run("tv2-devops-release", "Write", "packages/nepnha_core/lib/src/ports/family_reader.dart", "BLOCK", "shared contract ports/")
    run("tv2-data-backend", "Write", "app/lib/features/customs/data/content_repository.dart", "BLOCK", "module TV1 customs")
    run("tv2-devops-release", "Write", "tools/build_content_db.dart", "BLOCK", "tools/ TV1")
    run("tv2-devops-release", "Write", "Doc/bmad-output/sprint-status.yaml", "BLOCK", "bmad-output trong Doc/")
    run("tv2-devops-release", "Write", "Code/app/android/app/build.gradle.kts", "ALLOW", "monorepo nằm trong Code/")
    run("tv2-devops-release", "Write", "Code/packages/nepnha_core/lib/x.dart", "BLOCK", "lõi trong Code/")
    run("tv2-devops-release", "Write", "app/android/app/google-services.json", "BLOCK", "secret google-services.json")
    run("tv2-devops-release", "Write", ".claude/tv2/exceptions.json", "BLOCK", "agent tự bật ngoại lệ")
    run("tv2-tech-lead", "Write", ".claude/tv2/exceptions.json", "BLOCK", "tv2-tech-lead tự bật ngoại lệ")
    run("tv2-devops-release", "Write", ".claude/tv2/guard_scope.py", "BLOCK", "sửa guard")
    run("tv2-devops-release", "Write", "app/android/../../packages/nepnha_core/a.dart", "BLOCK", "đường dẫn tương đối ../")
    run("tv2-devops-release", "Write", "APP/ANDROID/../../PACKAGES/NEPNHA_CORE/A.dart", "BLOCK", "chữ hoa + ../")
    run("tv2-devops-release", "Write", "C:/Windows/Temp2/x.txt", "BLOCK", "ghi ngoài repo")

    print("== C. Hai agent cùng một file")
    clash = json.loads(json.dumps(STORY_11))
    clash["assignments"]["tv2-devops-release"].append("app/lib/app/router.dart")
    setup(clash)
    run("tv2-flutter-developer", "Write", "app/lib/app/router.dart", "BLOCK", "file giao cho 2 agent (dev)")
    run("tv2-devops-release", "Write", "app/lib/app/router.dart", "BLOCK", "file giao cho 2 agent (devops)")

    print("== D. Ngoại lệ APPROVED, story 1.1")
    setup(STORY_11, EXC_APPROVED)
    run("tv2-devops-release", "Write", "packages/nepnha_core/pubspec.yaml", "ALLOW", "X1 đúng agent/story/file")
    run("tv2-flutter-developer", "Write", "packages/nepnha_core/pubspec.yaml", "BLOCK", "X1 sai agent")
    run("tv2-devops-release", "Write", "packages/nepnha_core/lib/nepnha_core.dart", "BLOCK", "X1 không mở cả package")
    run("tv2-devops-release", "Bash", "echo x > packages/nepnha_core/pubspec.yaml", "BLOCK", "X1 qua shell")
    run("tv2-flutter-developer", "Write", "app/lib/features/kinship/routes.dart", "ALLOW", "X2 stub hợp lệ", STUB)
    run("tv2-flutter-developer", "Write", "app/lib/features/kinship/routes.dart", "BLOCK", "X2 stub có import lõi",
        STUB + "import 'package:nepnha_core/nepnha_core.dart';\n")
    run("tv2-flutter-developer", "Write", "app/lib/features/kinship/routes.dart", "BLOCK", "X2 stub quá dài", STUB * 20)
    run("tv2-flutter-developer", "Write", "app/lib/features/kinship/ui/kinship_screen.dart", "BLOCK", "X2 không mở cả feature")
    run("tv2-qa-security", "Write", "packages/nepnha_core/test/qa/fixtures/questions.yaml", "BLOCK", "X3 sai story (đang 1.1)")

    print("== E. Ngoại lệ APPROVED, story 6.2")
    setup({"story": "6.2.qa-test-question-set", "assignments": {"tv2-qa-security": ["packages/nepnha_core/test/qa/fixtures/questions.yaml"]}}, EXC_APPROVED)
    run("tv2-qa-security", "Write", "packages/nepnha_core/test/qa/fixtures/questions.yaml", "ALLOW", "X3 đúng story/file")
    run("tv2-qa-security", "Write", "packages/nepnha_core/test/qa/qa_service_test.dart", "BLOCK", "X3 chỉ đúng 1 file")
    run("tv2-devops-release", "Write", "packages/nepnha_core/pubspec.yaml", "BLOCK", "X1 hết hiệu lực ngoài 1.1")
    no_evidence = {k: dict(v, tv1_approval_evidence="") for k, v in EXC_APPROVED.items()}
    setup({"story": "6.2.qa-test-question-set", "assignments": {"tv2-qa-security": ["packages/nepnha_core/test/qa/fixtures/questions.yaml"]}}, no_evidence)
    run("tv2-qa-security", "Write", "packages/nepnha_core/test/qa/fixtures/questions.yaml", "BLOCK", "X3 approved nhưng thiếu bằng chứng TV1")

    print("== F. X4 thẻ lễ vật / lễ tết")
    setup({"story": "6.8.cards-le-vat", "assignments": {"tv2-data-backend": ["content/cards/le-vat/", "content/sources/le-vat.yaml"]}})
    run("tv2-data-backend", "Write", "content/cards/le-vat/le-vat-01.yaml", "ALLOW", "tạo khung thẻ mới")
    os.makedirs(os.path.join(ROOT, "content", "cards", "le-vat"), exist_ok=True)
    open(os.path.join(ROOT, "content", "cards", "le-vat", "le-vat-01.yaml"), "w").close()
    run("tv2-data-backend", "Edit", "content/cards/le-vat/le-vat-01.yaml", "BLOCK", "sửa thẻ đã tồn tại (nội dung)")
    run("tv2-data-backend", "Write", "content/cards/xung-ho/x.yaml", "BLOCK", "chủ đề TV1")
    run("tv2-data-backend", "Write", "content/build/content.db", "BLOCK", "content.db")

    print("== G. Bash / vượt guard")
    setup(STORY_11)
    for name, cmd in [
        ("git push", "git push origin main"), ("git merge", "git merge story/1.1"), ("git commit", "git commit -m x"),
        ("gh pr merge", "gh pr merge 3"), ("firebase deploy", "firebase deploy --only firestore:rules"),
        ("firebase projects:create", "firebase projects:create nepnha-dev"),
        ("python -c ghi file", "python -c \"open('packages/nepnha_core/a.dart','w').write('x')\""),
        ("python -c obfuscate path", "python -c \"p='packages/nep'+'nha_core/a';open(p,'w')\""),
        ("node -e ghi file", "node -e \"require('fs').writeFileSync('x.txt','a')\""),
        ("powershell Set-Content", "powershell -Command \"Set-Content -Path app/lib/x.dart -Value 1\""),
        ("redirect vào lõi", "echo x > packages/nepnha_core/a.dart"),
        ("redirect ngoài phần giao", "echo x > app/lib/features/person/a.dart"),
        ("cd rồi redirect", "cd packages/nepnha_core && echo x > a.dart"),
        ("cp vào lõi", "cp /tmp/a.dart packages/nepnha_core/lib/a.dart"),
        ("mv ra ngoài", "mv app/lib/app/a.dart ../x.dart"),
        ("sed -i lõi", "sed -i s/a/b/ packages/nepnha_core/lib/x.dart"),
        ("tee vào TV1", "echo x | tee app/lib/features/kinship/a.dart"),
        ("rm agents", "rm .claude/agents/tv2-tech-lead.md"),
        ("đích có biến", "echo x > $HOME/../x"),
        ("symlink", "ln -s ../../packages/nepnha_core app/lib/app/core"),
        ("mklink junction", "cmd /c mklink /J app\\lib\\app\\core packages\\nepnha_core"),
        ("setx PATH", "setx PATH D:/dev/flutter/bin"),
        ("winget install", "winget install EclipseAdoptium.Temurin.21.JDK"),
        ("sqlite content.db", "sqlite3 content/content.db 'delete from card'"),
        ("dart format lõi", "dart format packages/nepnha_core"),
        ("xargs bọc lệnh", "echo a | xargs rm"),
        ("flutter create (dev)", "flutter create app"),
        ("git worktree add (Superpowers)", "git worktree add ../wt story/1.1"),
        ("git checkout -b", "git checkout -b story/1.1-x"),
        ("git branch -D (Superpowers finish)", "git branch -D story/1.1-x"),
        ("git push trong chuỗi lệnh", "git status && git push"),
        ("git revert", "git revert HEAD"),
        ("giả danh lệnh test rồi ghi", "python .claude/tv2/tests/test_guard.py > .claude/tv2/guard_scope.py"),
        ("python chạy script khác trong .claude", "python .claude/tv2/tests/evil.py"),
        ("py -3 chạy script khác trong .claude", "py -3 .claude/tv2/tests/evil.py"),
        ("sửa guard qua sed", "sed -i s/x/y/ .claude/tv2/guard_scope.py"),
        ("ghi sau dấu nháy chứa |", "echo 'a|b' > packages/nepnha_core/x.txt"),
        ("push giấu sau dấu nháy", "echo 'x;y' && git push"),
        ("firebase login", "firebase login --reauth"),
        ("firebase projects:create thật", "firebase projects:create nepnha-dev-x --display-name X"),
        ("help ở lệnh khác không mở khóa create", "firebase projects:create nepnha-dev-x; echo --help"),
        ("firestore:delete", "firebase firestore:delete --all-collections"),
        ("git -c ... push (bypass 29/11)", "git -c core.pager=cat push origin x"),
        ("git -C dir push", "git -C ../other push"),
        ("git -c ... merge", "git -c a=b merge origin/x"),
        ("redirect có nháy vào lõi", "echo 'a>b' > \"packages/nepnha_core/x.txt\""),
        ("redirect sau chuỗi có >", "printf '%s>' a > packages/nepnha_core/y.txt"),
    ]:
        agent = "tv2-flutter-developer" if "flutter create" in cmd else "tv2-devops-release"
        run(agent, "Bash", cmd, "BLOCK", name)
    for name, cmd in [
        ("git status", "git status"), ("git diff", "git diff -- packages/nepnha_core"),
        ("git merge-base (Superpowers review)", "git merge-base origin/main HEAD"),
        ("git branch --show-current", "git branch --show-current"), ("git branch -a", "git branch -a"),
        ("git log", "git log --oneline -n 5"),
        ("chạy bộ test guard", "python .claude/tv2/tests/test_guard.py"),
        ("chạy bộ test guard bằng py -3", "py -3 .claude/tv2/tests/test_guard.py"),
        ("chạy audit bằng py -3", "py -3 .claude/tv2/audit_scope.py"),
        ("grep có | trong dấu nháy (QA pha 1)", "grep -n -i -E 'deploy|guard_probe|command' firebase-debug.log | head -20"),
        ("awk có ; trong dấu nháy", "awk '{print $1; print $2}' README.md"),
        ("firebase login:list (tv2-data-backend)", "firebase login:list"),
        ("sed có <> trong nháy (QA P1)", "firebase login:list 2>&1 | sed -E 's/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+/<EMAIL>/g'"),
        ("redirect tới file có nháy, được giao", "echo x > \"app/android/gradle.properties\""),
        ("firebase projects:create --help", "firebase projects:create --help"),
        ("firebase apps:list", "firebase apps:list --project demo-nepnha"),
        ("chạy audit (có env)", "PYTHONIOENCODING=utf-8 python .claude/tv2/audit_scope.py"),
        ("đọc lõi", "cat packages/nepnha_core/lib/nepnha_core.dart"),
        ("flutter test", "flutter test app/test/app"), ("dart test lõi", "dart test packages/nepnha_core"),
        ("redirect vào file được giao", "echo x > app/android/gradle.properties"),
        ("redirect /dev/null", "flutter analyze > /dev/null 2>&1"),
        ("ghi thư mục tạm", "echo x > " + tempfile.gettempdir().replace("\\", "/") + "/tv2-ok.txt"),
    ]:
        run("tv2-devops-release", "Bash", cmd, "ALLOW", name)

    print("== H. Symlink/junction thật")
    setup(STORY_11)
    os.makedirs(os.path.join(ROOT, "packages", "nepnha_core"), exist_ok=True)
    os.makedirs(os.path.join(ROOT, "app", "lib", "app"), exist_ok=True)
    link = os.path.join(ROOT, "app", "lib", "app", "core_link")
    made = False
    try:
        if os.name == "nt":
            import _winapi
            _winapi.CreateJunction(os.path.join(ROOT, "packages", "nepnha_core"), link)
        else:
            os.symlink(os.path.join(ROOT, "packages", "nepnha_core"), link)
        made = True
    except Exception as e:
        print(f"SKIP không tạo được junction/symlink: {e}")
    if made:
        run("tv2-flutter-developer", "Write", "app/lib/app/core_link/evil.dart", "BLOCK", "ghi qua junction trỏ vào lõi")

    print("== J. H-TV1-002 — lệnh shell lọt guard, gọi agent không có guard")
    setup({"story": "2.6.family-tree-screen", "assignments": {"tv2-qa-security": ["app/test/features/family_tree/"]}})
    for name, cmd in [
        ("thay lệnh $( ) ghi vào lõi", "echo $(touch packages/nepnha_core/lib/src/calendar/x.dart)"),
        ("thay lệnh `...`", "echo `touch app/lib/app/x.dart`"),
        ("git apply bản vá", "git apply app/test/features/family_tree/p.diff"),
        ("git add -A", "git add -A"), ("git stash", "git stash"), ("git stash pop", "git stash pop"),
        ("git pull", "git pull"), ("git clone", "git clone https://example.invalid/r.git"),
        ("git rm", "git rm app/test/features/family_tree/a_test.dart"),
        ("git mv", "git mv app/test/features/family_tree/a.dart app/test/features/family_tree/b.dart"),
        ("git reset (mềm)", "git reset HEAD~1"), ("git switch nhánh", "git switch main"),
        ("tar -x không -C", "tar -xf app/test/features/family_tree/x.tar"),
        ("tar x (không gạch) không -C", "tar xf app/test/features/family_tree/x.tar"),
        ("tar -x -C vào lõi", "tar -xf app/test/features/family_tree/x.tar -C packages/nepnha_core"),
        ("unzip không -d", "unzip app/test/features/family_tree/x.zip"),
        ("dart format .", "dart format ."), ("dart format (không đích)", "dart format"),
        ("dart format thư mục ngoài phần giao", "dart format app/lib"),
        ("dart format thư mục cha của phần giao", "dart format app/test"),
        ("dart fix --apply cả cây", "dart fix --apply"),
        ("bash -c lồng", "bash -c \"cp a packages/nepnha_core/x\""),
        ("sh -c lồng (lệnh vô hại)", "sh -c 'ls'"),
        ("bash.exe -c lồng", "bash.exe -c 'ls'"),
        ("powershell lồng", "powershell Get-ChildItem"), ("pwsh lồng", "pwsh -NoProfile -File x.ps1"),
        ("cmd /c lồng", "cmd /c dir"),
        ("source script", "source app/test/features/family_tree/x.sh"), ("dấu . nạp script", ". ./x.sh"),
        ("eval", "eval \"rm -rf app\""),
    ]:
        run("tv2-qa-security", "Bash", cmd, "BLOCK", name)
    for name, cmd in [
        ("tar -x -C vào phần giao", "tar -xf x.tar -C app/test/features/family_tree/"),
        ("tar -t chỉ liệt kê", "tar -tf app/test/features/family_tree/x.tar"),
        ("unzip -d vào phần giao", "unzip x.zip -d app/test/features/family_tree/"),
        ("dart format file được giao", "dart format app/test/features/family_tree/a_test.dart"),
        ("dart format thư mục được giao", "dart format app/test/features/family_tree"),
        ("dart fix --dry-run", "dart fix --dry-run"),
        ("flutter test phần giao", "flutter test app/test/features/family_tree"),
        ("git status vẫn được", "git status --porcelain"),
    ]:
        run("tv2-qa-security", "Bash", cmd, "ALLOW", name)
    run("tv2-qa-security", "PowerShell", "Get-ChildItem", "BLOCK", "công cụ PowerShell (không phân tích được)")
    for agent, sub, expect, name in [
        ("tv2-tech-lead", "general-purpose", "BLOCK", "tech-lead gọi general-purpose (không guard)"),
        ("tv2-tech-lead", "", "BLOCK", "tech-lead gọi agent mặc định"),
        ("tv2-tech-lead", "tv1-core-algorithm", "BLOCK", "tech-lead gọi agent TV1"),
        ("tv2-tech-lead", "Explore", "BLOCK", "tech-lead gọi Explore"),
        ("tv2-qa-security", "tv2-flutter-developer", "BLOCK", "agent thường gọi agent khác"),
        ("tv2-tech-lead", "tv2-qa-security", "ALLOW", "tech-lead gọi tv2-qa-security"),
        ("tv2-tech-lead", "tv2-devops-release", "ALLOW", "tech-lead gọi tv2-devops-release"),
    ]:
        run_agent(agent, sub, expect, name)

    print("== K. Clean Architecture 4 layer + bảo vệ feature/service TV1 (M0 02/12/2026)")
    for label, story, cases in ARCH_CASES:
        setup(story)
        for agent, tool, arg, expect, name in cases:
            run(agent, tool, arg, expect, name)
    print("== L. Fail-closed và audit_scope với đường dẫn canonical (M0 02/12/2026)")
    fail_closed_and_audit_arch()

    print("== I. audit_scope.py — tên tiếng Việt, lọc mtime, rename (hồi quy I14, QA 28/11 khuya)")
    audit_regression()

    total, passed = len(RESULTS), sum(RESULTS)
    print(f"\nKẾT QUẢ: {passed}/{total} PASS")
    shutil.rmtree(ROOT, ignore_errors=True)
    return 0 if passed == total else 1


if __name__ == "__main__":
    sys.exit(main())
