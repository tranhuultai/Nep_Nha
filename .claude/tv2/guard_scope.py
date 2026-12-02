#!/usr/bin/env python3
"""
Guard phạm vi file cho hệ thống agent TV2 (Nếp Nhà) — v2.

Gọi từ hook PreToolUse trong frontmatter của từng agent:
    python "$CLAUDE_PROJECT_DIR/.claude/tv2/guard_scope.py" <agent-name>
Đọc JSON hook từ stdin. Exit 0 = cho phép, exit 2 = chặn (stderr trả về agent). Fail-closed.

Write/Edit/NotebookEdit:
  0. Giải symlink/junction (realpath) rồi tính path tương đối với gốc repo.
  1. Ngoại lệ X1–X3 (.claude/tv2/exceptions.json, chỉ người dùng sửa): chỉ khớp ĐÚNG file,
     ĐÚNG agent, ĐÚNG story đang mở, status=approved và có bằng chứng TV1 đồng ý.
  2. GLOBAL_DENY: vùng TV1, planning, secrets, content.db, cấu hình agent.
  3. ROLE_ALLOW: vùng vai trò của agent.
  4. active-story.json: path phải được giao cho agent này và không giao cho agent khác.
  5. X4: file thẻ le-vat/le-tet chỉ được TẠO MỚI (khung); file đã tồn tại -> chỉ người sửa.
Bash/PowerShell:
  - Chặn push/merge/commit/tag/deploy/phát hành, tạo symlink/junction/hardlink.
  - Chặn interpreter inline (python -c, node -e, powershell -Command…) có thao tác ghi.
  - Trích đích ghi (>, >>, tee, cp, mv, rm, touch, sed -i, truncate, dd of=, install, rsync,
    mkdir) — có theo dõi `cd` — và áp dụng đúng kiểm tra của Write.
  - Lệnh nhắc tới vùng bảo vệ mà không thuộc nhóm lệnh chỉ đọc -> chặn.
  - H-TV1-002: chặn $( ) và `...`; git add/stash/apply/rm/mv/switch/reset/pull...; giải nén không -C/-d;
    dart format/fix --apply không chỉ rõ đích trong phần giao; bash -c, sh -c, cmd /c, powershell, source, eval.
PowerShell: chặn (agent TV2 dùng Bash).
Agent/Task: chỉ tv2-tech-lead được gọi 4 agent tv2-* còn lại (hook matcher phải gồm Agent|Task).
Kiến trúc 4 layer (ADR-019 PROPOSED, M0 02/12/2026): ROLE_ALLOW chỉ là TRẦN thô của vai trò; phạm vi thật của từng
checkpoint M1–M6 là danh sách path tường minh trong active-story.json. Mọi feature (features/ và presentation/) và
4 service của TV1 (gói T2, T3) bị cấm với mọi agent TV2; chỉ 7 feature TV2 được cấp trong ROLE_ALLOW.
Giới hạn còn lại: chạy một file script (python x.py) tự ghi file thì không phân tích được;
dùng audit_scope.py (git status) để phát hiện sau.
"""
import json
import os
import re
import shlex
import sys
import tempfile

AGENTS = {"tv2-tech-lead", "tv2-flutter-developer", "tv2-data-backend", "tv2-qa-security", "tv2-devops-release"}

GLOBAL_DENY = [
    (r"^packages/nepnha_core/", "packages/nepnha_core/ là vùng của TV1 (lõi, gồm shared contracts models/ports/result). Tạo yêu cầu bàn giao."),
    (r"^app/(lib|test)/(features|presentation)/(kinship|customs|ritual|today|calendar|family_rules|reminders|export)/",
     "Feature của TV1 (kinship/customs/ritual và today/calendar/family_rules/reminders/export theo gói T2, T3 + guard TV1), cả features/ lẫn presentation/."),
    (r"^app/(lib|test)/services/(notification|ics|pdf_export|nepnha_archive)_service(_test)?\.dart$",
     "4 service của TV1 (gói T2, T3): notification, ics, pdf_export, nepnha_archive."),
    (r"^tools/", "tools/ thuộc TV1 (content pipeline)."),
    (r"(^|/)bmad-output/", "bmad-output/ là tài liệu planning chung; chỉ người dùng cập nhật."),
    (r"(^|/)docs?/planning/", "Tài liệu planning thuộc TV1."),
    (r"(^|/)claude\.md$", "CLAUDE.md chỉ đổi khi cả hai thành viên đồng ý."),
    (r"(^|/)content\.db$", "content.db là artifact dựng tự động, không sửa tay (ADR-015)."),
    (r"^content/(?!cards/le-vat/|cards/le-tet/|sources/le-vat\.yaml$|sources/le-tet\.yaml$)",
     "content/ chỉ được ghi trong le-vat và le-tet (story 6.8, 6.10)."),
    (r"(^|/)(google-services\.json|key\.properties|[^/]*\.jks|[^/]*\.keystore|[^/]*\.p12|\.env(\.[^/]*)?|service-account[^/]*\.json)$",
     "File bí mật/cấu hình Firebase do người dùng tự đặt vào; agent không tạo hay sửa."),
    (r"^\.claude/(agents/|settings[^/]*\.json$|tv2/(guard_scope\.py|audit_scope\.py|team-rules\.md|exceptions\.json|tests/))",
     "Cấu hình agent, guard, ngoại lệ và quy tắc nhóm chỉ người dùng sửa."),
    (r"^\.git/", "Không ghi trực tiếp vào .git/."),
]

HANDOFF = r"^\.claude/tv2/handoffs/"

ROLE_ALLOW = {
    "tv2-tech-lead": [r"^\.claude/tv2/(work|handoffs|reports)/"],
    "tv2-flutter-developer": [
        r"^app/lib/main\.dart$",
        r"^app/lib/app/",
        r"^app/lib/features/(auth|family_tree|person|death_date|recording|backup|account)/",
        r"^app/lib/presentation/(auth|family_tree|person|death_date|recording|backup|account)/",
        r"^docs/modules/app-features\.md$",
        HANDOFF,
    ],
    "tv2-data-backend": [
        r"^app/lib/data/",
        r"^app/lib/domain/(repositories|entities|services)/",
        r"^app/lib/infrastructure/(database|storage)/",
        r"^app/lib/services/",
        r"^firebase/(?!test/)",
        r"^app/assets/fonts/",
        r"^content/cards/le-(vat|tet)/",
        r"^content/sources/le-(vat|tet)\.yaml$",
        r"^docs/modules/app-(data|services)\.md$",
        HANDOFF,
    ],
    "tv2-qa-security": [
        r"^app/test/",
        r"^firebase/test/",
        r"^docs/testing/(device-matrix|report-tv1-features)\.md$",
        r"^\.claude/tv2/reports/",
        HANDOFF,
    ],
    "tv2-devops-release": [
        r"^pubspec\.yaml$",
        r"^melos\.yaml$",
        r"^app/pubspec\.yaml$",
        r"^app/android/",
        r"^\.github/",
        r"^\.gitignore$",
        r"^analysis_options\.yaml$",
        r"^site/",
        r"^docs/release/",
        r"^readme\.md$",
        HANDOFF,
    ],
}

STORY_EXEMPT = [r"^\.claude/tv2/"]
CREATE_ONLY = r"^content/(cards/le-(vat|tet)/|sources/le-(vat|tet)\.yaml$)"  # X4

BASH_DENY = [
    (r"\bgit\b[^|;&\n]*?\spush\b", "Không tự push. Người dùng tự push/mở PR."),
    (r"\bgit\b(?:\s+-\S+(?:\s+(?!-)\S+)?)*?\s+(merge(?!-base)|rebase|cherry-pick|commit|tag|am|revert)\b", "Commit/merge/rebase/tag do người dùng làm (ADR-015). Bước 'commit' trong skill Superpowers được thay bằng báo cáo cho người dùng."),
    # H-TV1-002: git có ghi cây làm việc/index (apply sửa mọi file, add -A stage cả repo, stash giấu thay đổi của người khác).
    (r"\bgit\b(?:\s+-\S+(?:\s+(?!-)\S+)?)*?\s+(add|stash|apply|rm|mv|switch|reset|pull|fetch|clone|init|submodule|"
     r"filter-branch|replace|notes|gc|prune)\b",
     "Thao tác git có ghi (add, stash, apply, rm, mv, switch, reset, pull...) do người dùng làm (ADR-015)."),
    (r"\$\(|`", "Không dùng thay lệnh $( ) hoặc `...` (có thể giấu lệnh ghi file) — H-TV1-002."),
    (r"\bgit\s+worktree\b", "Worktree chưa tương thích guard (thư mục ngoài vùng đã kiểm thử). Dùng một nhánh story/<id>-<slug> do người dùng tạo."),
    (r"\bgit\s+(switch|checkout)\s+(-[bBc]|--orphan)\b|\bgit\s+branch\s+(?!--list\b|-a\b|-r\b|-v\b|--show-current\b)[\w./-]+", "Tạo/xóa nhánh do người dùng làm (ADR-015)."),
    (r"\bgit\s+(reset\s+--hard|clean\s+-[a-z]*f|branch\s+-[dD]|checkout\s+--\s|restore\b|update-ref|config\b)", "Thao tác git khó hoàn tác hoặc đổi cấu hình: để người dùng làm."),
    (r"\bgh\s+(pr\s+merge|release|repo\s+(create|delete))\b", "Không tự merge PR / tạo release / tạo repo."),
    (r"\bfirebase\s+(deploy|projects:create|apps:create|init|login(?!:list)|logout|use\s+--add)\b(?![^|;&]*\s(--help|-h)\b)", "Thao tác Firebase thật cần người dùng tự chạy sau khi duyệt."),
    (r"\bfirebase\s+\S*:(delete|set|create)\b(?![^|;&]*\s(--help|-h)\b)", "Không tạo/xóa/đổi tài nguyên Firebase thật."),
    (r"\b(fastlane|supply)\b|androidpublisher|play\.googleapis", "Không phát hành Google Play."),
    (r"\bsqlite3\b[^|;&]*content\.db", "Không sửa content.db bằng tay."),
    (r"--no-verify\b", "Không bỏ qua hook."),
    (r"\bln\s+(-[a-z]*s|--symbolic)|\bmklink\b|New-Item[^|;&]*-ItemType\s+(SymbolicLink|Junction|HardLink)|\bfsutil\s+hardlink", "Không tạo symlink/junction/hardlink (có thể dùng để vượt guard)."),
    (r"\b(setx|reg\s+(add|delete)|Set-ItemProperty|\[Environment\]::SetEnvironmentVariable)\b", "Không đổi biến môi trường/registry: cần người dùng duyệt."),
    (r"\b(winget|choco|scoop)\s+(install|uninstall|upgrade)|\bmsiexec\b|Start-Process[^|;&]*-Verb\s+RunAs", "Cài/gỡ phần mềm cần người dùng duyệt."),
    (r"\b(chmod|attrib|icacls|takeown)\b[^|;&]*(guard_scope|audit_scope|\.claude)", "Không đổi quyền file cấu hình agent."),
]
INLINE_INTERP = r"\b(python3?|py|node|deno|ruby|perl|php|powershell(\.exe)?|pwsh|cmd(\.exe)?|bash|sh)\b[^|;&]*?\s(-c|-e|--eval|-Command|-EncodedCommand|/c)\b"
INLINE_WRITE = r"(open\s*\(|\.write|write_text|write_bytes|writeFile|appendFile|createWriteStream|Set-Content|Add-Content|Out-File|New-Item|Copy-Item|Move-Item|Remove-Item|Rename-Item|shutil|os\.(remove|unlink|rename|replace|makedirs|mkdir|symlink|link)|unlink|rmtree|>\s*\S)"
PROTECTED_TOKENS = r"(nepnha_core|(features|presentation)/(kinship|customs|ritual|today|calendar|family_rules|reminders|export)|(notification|ics|pdf_export|nepnha_archive)_service|(^|[\s\"'=/])tools/|bmad-output|claude\.md|content\.db|\.claude/(agents|settings|tv2/(guard_scope|audit_scope|team-rules|exceptions|tests))|google-services|\.jks|key\.properties|\.env\b)"
SAFE_RUN = r"^(?:\w+=\S+\s+)*(python3?|py)(\.exe)?(?:\s+-3)?\s+(\"?\$CLAUDE_PROJECT_DIR/|\./)?\.claude/tv2/(tests/test_guard\.py|audit_scope\.py)\"?\s*$"
READ_ONLY_CMDS = {"cat", "head", "tail", "less", "more", "grep", "rg", "ls", "find", "wc", "diff", "stat", "file",
                  "sha256sum", "md5sum", "echo", "printf", "pwd", "test", "[", "true", "type", "which", "where",
                  "flutter", "dart", "melos", "jq", "sort", "uniq", "cut", "awk", "tr", "basename", "dirname", "realpath", "readlink", "tree", "du"}
READ_ONLY_GIT = {"status", "diff", "log", "show", "ls-files", "blame", "rev-parse", "branch", "remote", "describe", "grep", "merge-base"}
WRITE_CMDS = {"cp", "mv", "rm", "touch", "mkdir", "tee", "sed", "truncate", "dd", "install", "rsync", "rmdir", "unzip", "tar", "curl", "wget"}
# H-TV1-002: lệnh bị chặn khi đứng ở vị trí lệnh — guard không phân tích được lệnh bên trong.
HEAD_DENY = {
    "eval": "Không dùng eval.",
    "source": "Không nạp script bằng source/.: guard không phân tích được.",
    ".": "Không nạp script bằng source/.: guard không phân tích được.",
    "powershell": "Không gọi PowerShell lồng trong Bash: guard không phân tích được.",
    "pwsh": "Không gọi PowerShell lồng trong Bash: guard không phân tích được.",
}
NESTED_SHELLS = {"bash", "sh", "zsh", "dash"}
LEAD = "tv2-tech-lead"
LEAD_MAY_CALL = AGENTS - {LEAD}


class Deny(Exception):
    pass


def deny(msg: str) -> None:
    raise Deny(msg)


def norm(p: str) -> str:
    return os.path.normcase(os.path.realpath(p))


def project_root(data: dict) -> str:
    return norm(os.environ.get("CLAUDE_PROJECT_DIR") or data.get("cwd") or os.getcwd())


def resolve(path: str, base: str) -> str:
    path = path.strip().strip("\"'")
    if re.match(r"^/[a-zA-Z]/", path):  # /d/foo (Git Bash) -> D:/foo
        path = path[1] + ":" + path[2:]
    return norm(path if os.path.isabs(path) else os.path.join(base, path))


def rel_of(abs_path: str, root: str):
    try:
        if os.path.commonpath([abs_path, root]) != root:
            return None
    except ValueError:
        return None
    rel = os.path.relpath(abs_path, root).replace("\\", "/").lower()
    rel = "" if rel == "." else rel
    return rel[5:] if rel.startswith("code/") else rel


def in_temp(abs_path: str) -> bool:
    tmp = norm(tempfile.gettempdir())
    return abs_path.startswith(tmp + os.sep)


def load_json(root: str, *parts):
    f = os.path.join(root, *parts)
    if not os.path.exists(f):
        return None
    with open(f, encoding="utf-8") as fh:
        return json.load(fh)


def clean_prefix(pre: str) -> str:
    pre = pre.replace("\\", "/").lower()
    while pre.startswith("./"):
        pre = pre[2:]
    return pre[5:] if pre.startswith("code/") else pre


def matches_prefix(rel: str, prefixes) -> bool:
    for pre in prefixes or []:
        pre = clean_prefix(pre)
        if (pre.endswith("/") and rel.startswith(pre)) or rel == pre:
            return True
    return False


def active_story_id(active) -> str:
    return str((active or {}).get("story", ""))


def story_matches(active, story: str) -> bool:
    sid = active_story_id(active)
    return sid == story or sid.startswith(story + ".")


def exception_for(agent: str, rel: str, root: str, active):
    """Trả về mã ngoại lệ nếu path được phép theo exceptions.json, ngược lại None."""
    exc = load_json(root, ".claude", "tv2", "exceptions.json") or {}
    for code, e in (exc.get("exceptions") or {}).items():
        if e.get("status") != "approved" or not str(e.get("tv1_approval_evidence", "")).strip():
            continue
        if e.get("agent") != agent or not story_matches(active, str(e.get("story", ""))):
            continue
        if rel in [clean_prefix(p) for p in e.get("paths", [])]:
            return code
    return None


def check_stub_content(code: str, data: dict) -> None:
    """X2: chỉ cho phép stub nhỏ, không logic nghiệp vụ TV1."""
    if code != "X2":
        return
    inp = data.get("tool_input", {}) or {}
    text = inp.get("content") or inp.get("new_string") or ""
    if len(text.splitlines()) > 30 or re.search(r"package:nepnha_core|class\s+\w+(Service|Repository|Controller)\b|@riverpod", text):
        deny("X2 chỉ cho phép routes.dart stub ≤ 30 dòng, không import nepnha_core, không service/controller.")


def check_path(agent: str, abs_path: str, root: str, data: dict, *, is_dir: bool = False, from_bash: bool = False) -> None:
    rel = rel_of(abs_path, root)
    if rel is None:
        if in_temp(abs_path):
            return
        deny(f"'{abs_path}' nằm ngoài repo. Chỉ ghi trong repo hoặc thư mục tạm.")
    if rel == "":
        deny("Không được thao tác trên chính thư mục gốc repo.")
    probe = rel + "/" if is_dir else rel
    active = load_json(root, ".claude", "tv2", "work", "active-story.json")

    code = None if is_dir else exception_for(agent, rel, root, active)
    if code:
        if from_bash:
            deny(f"{rel}: ngoại lệ {code} chỉ áp dụng cho công cụ Write/Edit, không qua shell.")
        check_stub_content(code, data)
    else:
        for pat, msg in GLOBAL_DENY:
            if re.search(pat, probe):
                deny(f"{rel}: {msg}")
        if not any(re.search(p, probe) for p in ROLE_ALLOW[agent]):
            if is_dir and any(p.lstrip("^").startswith(re.escape(rel)) or p.lstrip("^").startswith(rel) for p in ROLE_ALLOW[agent]):
                return  # tạo thư mục cha của vùng được phép
            deny(f"{rel}: ngoài vùng vai trò của {agent}. Báo Tech Lead để giao đúng agent.")
        if any(re.search(p, probe) for p in STORY_EXEMPT):
            return

    if not active:
        deny("Chưa có story đang chạy (.claude/tv2/work/active-story.json). Tech Lead phải mở story trước.")
    assignments = active.get("assignments", {}) or {}
    mine = assignments.get(agent)
    if is_dir:
        if not any(clean_prefix(p).startswith(probe) or probe.startswith(clean_prefix(p)) for p in mine or []):
            deny(f"{rel}/: thư mục không liên quan phần việc của {agent} trong story {active_story_id(active)}.")
        return
    if not matches_prefix(rel, mine):
        deny(f"{rel}: không thuộc phần việc được giao cho {agent} trong story {active_story_id(active)}.")
    others = [a for a, pres in assignments.items() if a != agent and matches_prefix(rel, pres)]
    if others:
        deny(f"{rel}: đồng thời được giao cho {', '.join(others)}. Một file chỉ một agent ghi — Tech Lead sửa phân công.")
    if re.search(CREATE_ONLY, rel) and os.path.exists(abs_path):
        deny(f"{rel}: X4 — agent chỉ được tạo khung thẻ mới; nội dung thẻ đã tồn tại do TV2 tự soạn/sửa.")


# ---------------- Bash ----------------
def split_segments(text: str):
    """Tách lệnh theo ; && || | xuống dòng — KHÔNG tách bên trong dấu nháy."""
    segs, buf, quote, i = [], [], None, 0
    while i < len(text):
        c = text[i]
        if quote:
            buf.append(c)
            if c == quote:
                quote = None
        elif c in ("'", '"'):
            quote = c
            buf.append(c)
        elif text.startswith(("&&", "||"), i):
            segs.append("".join(buf)); buf = []; i += 2; continue
        elif c in (";", "|", "\n"):
            segs.append("".join(buf)); buf = []
        else:
            buf.append(c)
        i += 1
    segs.append("".join(buf))
    return segs
REDIR = re.compile(r"(?<![0-9&<>])(?:&?>>?|>\|)\s*(\"[^\"]+\"|'[^']+'|[^\s;|&<>]+)")


def mask_quotes(seg: str) -> str:
    """Thay nội dung BÊN TRONG dấu nháy bằng 'x' (giữ dấu nháy) để '>' trong chuỗi
    như sed 's/a/<b>/g' không bị hiểu là chuyển hướng. Đích chuyển hướng có nháy
    (> "a b") được khôi phục từ chuỗi gốc theo cùng vị trí."""
    out, quote = [], None
    for c in seg:
        if quote:
            if c == quote:
                quote = None
                out.append(c)
            else:
                out.append("x")
        elif c in ("'", '"'):
            quote = c
            out.append(c)
        else:
            out.append(c)
    return "".join(out)


def find_redirect_targets(seg: str):
    masked = mask_quotes(seg)
    for m in REDIR.finditer(masked):
        s, e = m.span(1)
        yield seg[s:e].strip("\"'")


def write_targets(tokens):
    """Trả về (danh sách đích ghi, danh sách thư mục tạo) cho một lệnh đã tách token."""
    if not tokens:
        return [], []
    cmd = os.path.basename(tokens[0]).lower()
    args = [t for t in tokens[1:] if not t.startswith("-")]
    files, dirs = [], []
    if cmd in ("cp", "mv", "install", "rsync") and args:
        files.append(args[-1])
        if cmd == "mv":
            files.extend(args[:-1])
    elif cmd in ("rm", "touch", "truncate", "tee"):
        files.extend(args)
    elif cmd in ("mkdir", "rmdir"):
        dirs.extend(args)
    elif cmd == "sed" and any(t.startswith("-i") or t == "--in-place" for t in tokens[1:]):
        files.extend(args[1:] if args else [])
    elif cmd == "dd":
        files.extend(t[3:] for t in tokens[1:] if t.startswith("of="))
    elif cmd in ("curl", "wget"):
        for i, t in enumerate(tokens):
            if t in ("-o", "--output", "-O", "--output-document") and i + 1 < len(tokens):
                files.append(tokens[i + 1])
    elif cmd in ("unzip", "tar", "bsdtar", "7z"):
        # H-TV1-002: giải nén không ghi rõ đích sẽ ghi vào thư mục hiện tại, đè bất kỳ đâu.
        extracting = cmd in ("unzip", "7z") or "--extract" in tokens or any(
            (t.startswith("-") and not t.startswith("--") and "x" in t) or t[:1] == "x" for t in tokens[1:2])
        target = None
        for i, t in enumerate(tokens):
            if t in ("-d", "-C", "--directory") and i + 1 < len(tokens):
                target = tokens[i + 1]
            elif t.startswith("--directory="):
                target = t.split("=", 1)[1]
        if extracting and target is None:
            deny(f"{cmd}: giải nén phải ghi rõ thư mục đích (-C hoặc -d) trong phần được giao.")
        if target:
            dirs.append(target)
    return files, dirs


def check_dart_format(tokens, agent, root, base, data):
    """H-TV1-002: dart format / dart fix --apply phải chỉ rõ file/thư mục, mỗi đích kiểm như Write."""
    if len(tokens) < 2 or os.path.basename(tokens[0]).lower().removesuffix(".bat") not in ("dart", "flutter") \
            or tokens[1] not in ("format", "fix"):
        return
    if tokens[1] == "fix" and "--apply" not in tokens:
        return  # dart fix --dry-run chỉ đọc
    paths = [t for t in tokens[2:] if not t.startswith("-")]
    if not paths or any(p in (".", "./", "..") for p in paths):
        deny(f"{tokens[0]} {tokens[1]}: phải chỉ rõ file/thư mục được giao, không chạy trên cả cây (sẽ sửa file của TV1).")
    for p in paths:
        target = resolve(p, base)
        is_dir = os.path.isdir(target) or not os.path.splitext(p)[1]
        check_path(agent, target, root, data, is_dir=is_dir, from_bash=True)
        if is_dir:  # check_path cho qua thư mục CHA của phần được giao; format thì phải nằm TRONG phần đó
            probe = (rel_of(target, root) or "").rstrip("/") + "/"
            active = load_json(root, ".claude", "tv2", "work", "active-story.json") or {}
            mine = [x for x in ((active.get("assignments") or {}).get(agent) or []) if x.endswith("/")]
            if not matches_prefix(probe, mine):
                deny(f"{tokens[0]} {tokens[1]} {p}: thư mục rộng hơn phần được giao cho {agent}.")


def check_bash(agent: str, cmd: str, data: dict) -> None:
    text = cmd.replace("\\", "/")
    for pat, msg in BASH_DENY:
        if re.search(pat, text, re.IGNORECASE):
            deny(msg)
    if re.search(INLINE_INTERP, text, re.IGNORECASE) and re.search(INLINE_WRITE, text, re.IGNORECASE):
        deny("Interpreter inline có thao tác ghi file. Dùng công cụ Write/Edit trong phạm vi được giao.")
    if re.search(r"\bflutter\s+create\b", text) and agent != "tv2-devops-release":
        deny("Chỉ tv2-devops-release được chạy `flutter create` (và chỉ khi story giao thư mục đích).")

    root = project_root(data)
    base = norm(data.get("cwd") or root)
    for seg in split_segments(text):
        seg = seg.strip()
        if not seg:
            continue
        for tgt in find_redirect_targets(seg):
            if tgt in ("/dev/null", "nul", "NUL") or tgt.startswith("&"):
                continue
            if re.search(r"[$`*?{]", tgt):
                deny(f"Đích ghi '{tgt}' có biến/ký tự đại diện; dùng đường dẫn tường minh.")
            check_path(agent, resolve(tgt, base), root, data, from_bash=True)
        try:
            masked = mask_quotes(seg)
            spans = [m.span() for m in REDIR.finditer(masked)]
            no_redir = "".join(ch if not any(a <= i < b for a, b in spans) else " " for i, ch in enumerate(seg))
            tokens = shlex.split(no_redir, posix=True)
        except ValueError:
            deny("Không phân tích được lệnh shell (dấu nháy lệch).")
        while tokens and re.match(r"^\w+=", tokens[0]):  # VAR=x cmd
            tokens = tokens[1:]
        if tokens and tokens[0] in ("sudo", "env", "command", "exec", "nohup", "time", "xargs"):
            deny(f"Không dùng '{tokens[0]}' để bọc lệnh.")
        head = os.path.basename(tokens[0]).lower().removesuffix(".exe") if tokens else ""
        if head in HEAD_DENY:
            deny(HEAD_DENY[head])
        if head in NESTED_SHELLS and any(re.match(r"^-[a-z]*c", t) for t in tokens[1:]):
            deny("Không lồng shell (bash -c, sh -c): guard không phân tích được lệnh bên trong.")
        if head == "cmd" and any(t.lower() in ("/c", "/k") for t in tokens[1:]):
            deny("Không gọi cmd /c, /k: guard không phân tích được lệnh bên trong.")
        if tokens and tokens[0] == "cd":
            base = resolve(tokens[1], base) if len(tokens) > 1 else root
            continue
        files, dirs = write_targets(tokens)
        for t in files + dirs:
            if re.search(r"[$`*?{]", t):
                deny(f"Đích ghi '{t}' có biến/ký tự đại diện; dùng đường dẫn tường minh.")
        for t in files:
            check_path(agent, resolve(t, base), root, data, from_bash=True)
        for t in dirs:
            check_path(agent, resolve(t, base), root, data, is_dir=True, from_bash=True)
        check_dart_format(tokens, agent, root, base, data)
        if re.match(SAFE_RUN, seg, re.IGNORECASE):
            continue  # chạy bộ test guard / audit (các file này agent không sửa được)
        if tokens and re.search(PROTECTED_TOKENS, seg, re.IGNORECASE):
            head = os.path.basename(tokens[0]).lower()
            ok = head in READ_ONLY_CMDS and head not in WRITE_CMDS and not re.search(r"-delete\b|-exec\b|-i\b", seg)
            if head in ("dart", "flutter", "melos") and any(t in ("format", "fix", "create", "clean", "exec", "run") for t in tokens[1:]):
                ok = False  # các lệnh này có thể ghi file trong vùng bảo vệ
            if head == "git":
                ok = len(tokens) > 1 and tokens[1] in READ_ONLY_GIT
            if not ok:
                deny("Lệnh shell chạm vùng được bảo vệ mà không phải lệnh chỉ đọc.")


def main() -> int:
    try:
        sys.stderr.reconfigure(encoding="utf-8")
    except Exception:
        pass
    try:
        agent = sys.argv[1] if len(sys.argv) > 1 else ""
        if agent not in AGENTS:
            deny(f"Tên agent không hợp lệ cho guard: '{agent}'.")
        raw = sys.stdin.buffer.read().decode("utf-8", "replace")
        data = json.loads(raw or "{}")
        tool = data.get("tool_name", "")
        inp = data.get("tool_input", {}) or {}
        if tool in ("Write", "Edit", "MultiEdit", "NotebookEdit"):
            path = inp.get("file_path") or inp.get("notebook_path") or ""
            if not path:
                deny("Không xác định được file đích.")
            root = project_root(data)
            check_path(agent, resolve(path, root), root, data)
        elif tool == "Bash":
            check_bash(agent, inp.get("command", ""), data)
        elif tool == "PowerShell":
            deny("Agent TV2 dùng Bash (Git Bash); lệnh PowerShell không qua được bộ phân tích của guard.")
        elif tool in ("Agent", "Task"):
            # H-TV1-002: Agent(...) trong frontmatter không ràng buộc khi tech-lead chạy làm subagent.
            sub = str(inp.get("subagent_type") or "").strip()
            if agent != LEAD:
                deny("Chỉ tv2-tech-lead được gọi agent khác.")
            if sub not in LEAD_MAY_CALL:
                deny(f"tv2-tech-lead chỉ được gọi {', '.join(sorted(LEAD_MAY_CALL))}; không dùng '{sub or 'mặc định'}' (agent không có guard).")
        return 0
    except Deny as d:
        sys.stderr.write("[TV2 guard] CHẶN: " + str(d) + "\n")
        return 2
    except Exception as exc:  # fail-closed
        sys.stderr.write(f"[TV2 guard] CHẶN: lỗi guard ({type(exc).__name__}: {exc}); chặn để an toàn.\n")
        return 2


if __name__ == "__main__":
    sys.exit(main())
