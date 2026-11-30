#!/usr/bin/env python3
"""
Guard phạm vi file cho hệ thống agent TV1 (Nếp Nhà). Fork từ .claude/tv2/guard_scope.py (v2, PR #1),
không import hay đọc file nào trong .claude/tv2/ lúc chạy.

Gọi từ hook PreToolUse trong frontmatter của từng agent tv1-*:
    py -3 "$CLAUDE_PROJECT_DIR/.claude/tv1/guard_scope.py" <agent> || exit 2
Đọc JSON hook từ stdin. Exit 0 = cho phép, exit 2 = chặn (stderr trả về agent). Lỗi bên trong cũng chặn.

Write/Edit/MultiEdit/NotebookEdit:
  0. realpath (giải symlink/junction, tên ngắn 8.3) rồi tính đường dẫn tương đối với gốc dự án.
     Gốc là repo (có thư mục Code/): file dự án phải nằm trong Code/, ngoài Code/ chỉ ghi .claude/tv1/.
     Đường dẫn chỉ khác gốc ở dạng Unicode (NFC/NFD) bị chặn kèm thông báo riêng.
  1. Ngoại lệ trong .claude/tv1/exceptions.json (chỉ người dùng sửa): đúng file, agent, story đang mở,
     status=approved, có approval_evidence, chưa quá expires; chỉ qua Write/Edit.
  2. GLOBAL_DENY: vùng TV2, kế hoạch, bí mật, content.db, cấu hình agent, .git, .github.
  3. ROLE_ALLOW: vùng của từng agent (PROMPT v3 §4). Hợp đồng lõi chỉ ghi trong story 1.2.
  4. active-story.json: file phải được giao cho đúng agent này và không giao cho agent khác.
  5. Nội dung do người soạn (thẻ, nguồn, văn khấn, câu gợi ý, từ chối): agent chỉ TẠO file khung mới.
Bash: chặn git ghi (add/commit/push/stash/apply/checkout...), deploy, phát hành, symlink, thay lệnh $( ),
  powershell/cmd lồng, interpreter inline có ghi, giải nén không ghi rõ đích, dart format/fix không chỉ rõ
  file; trích đích ghi (>, tee, cp, mv, rm, touch, sed -i, mkdir...) và kiểm như Write.
Agent/Task: chỉ tv1-tech-lead được gọi 4 agent TV1 còn lại. PowerShell: chặn (agent TV1 chỉ dùng Bash).
Giới hạn: script tự ghi file (python x.py, dart run x.dart) không phân tích được; audit_scope.py bắt sau.
"""
import datetime
import json
import os
import re
import shlex
import sys
import tempfile
import unicodedata
from typing import NoReturn

AGENTS = {"tv1-tech-lead", "tv1-core-algorithm", "tv1-knowledge-engineer", "tv1-flutter-developer", "tv1-qa-research"}
LEAD_MAY_CALL = AGENTS - {"tv1-tech-lead"}
TV2_FEATURES = "auth|family_tree|person|death_date|recording|backup|account"
# Gói T2, T3 (kế hoạch v2.1, 30/11): TV1 nhận today, calendar, family_rules, reminders, export và 4 service.
TV1_FEATURES = "kinship|customs|ritual|today|calendar|family_rules|reminders|export"
TV1_SERVICES = "(notification|ics|nepnha_archive|pdf_export)_service"
OUTSIDE = "\0ngoai-code\0"

GLOBAL_DENY = [
    (r"^\.git/", "Không ghi trực tiếp vào .git/."),
    (r"^\.github/", ".github/ ở gốc repo thuộc TV2 (architecture.md §4); workflow của TV1 (X4, X5) do người dùng ghi từ bản nháp."),
    (r"^readme\.md$", "README.md ở gốc repo thuộc TV2 (story 10.9)."),
    (r"^\.claude/(agents/|settings[^/]*\.json$|tv2/|tv1/(guard_scope\.py|audit_scope\.py|team-rules\.md|exceptions\.json|tests/|\.gitignore$))",
     "Cấu hình agent, guard, ngoại lệ và quy tắc nhóm (TV1, TV2) chỉ người dùng sửa."),
    (r"(^|/)claude\.md$", "CLAUDE.md chỉ đổi khi cả hai thành viên đồng ý."),
    (r"(^|/)bmad-output/", "bmad-output/ là kế hoạch chung: agent ghi đề xuất vào .claude/tv1/work/, người dùng cập nhật."),
    (r"(^|/)docs?/planning/", "Tài liệu planning: agent chỉ đề xuất, người dùng cập nhật."),
    (r"(^|/)content\.db$", "content.db chỉ được sinh bằng `dart run tools/build_content_db.dart` (ADR-015)."),
    (r"(^|/)(google-services\.json|key\.properties|[^/]*\.jks|[^/]*\.keystore|[^/]*\.p12|\.env(\.[^/]*)?|service-account[^/]*\.json)$",
     "File bí mật/cấu hình do người dùng tự đặt vào; agent không tạo hay sửa."),
    (r"^core/", "Đường dẫn chuẩn của lõi là packages/nepnha_core/ (một số tài liệu viết tắt là core/)."),
    (r"^(pubspec\.yaml|melos\.yaml|analysis_options\.yaml|\.gitignore|\.gitattributes|pubspec\.lock)$",
     "File cấu hình workspace thuộc TV2 (story 1.1)."),
    (rf"^app/(pubspec\.yaml|android/|lib/(main\.dart|app/|data/|services/(?!{TV1_SERVICES}\.dart$)))", "Vùng của TV2 (app shell, dữ liệu, dịch vụ, Android)."),
    (rf"^app/(lib|test)/features/({TV2_FEATURES})/", "Tính năng của TV2."),
    (rf"^app/test/(?!features/({TV1_FEATURES})/|services/({TV1_SERVICES}_test\.dart)?$)", "Test của TV2."),
    (r"^(firebase|site)/", "Firebase và trang chính sách thuộc TV2."),
    (r"^docs/(release/|testing/(device-matrix|report-tv1-features)\.md$|modules/app-)", "Tài liệu của TV2."),
    (r"^content/(cards/le-(vat|tet)/|sources/le-(vat|tet)\.yaml$)", "Thẻ Lễ vật, Lễ tết thuộc TV2 (story 6.8, 6.10)."),
    (r"^packages/nepnha_core/test/qa/fixtures/questions\.yaml$", "questions.yaml là ngoại lệ X3 của TV2 (story 6.2); TV1 chỉ đọc."),
    (r"^docs/(research|testing)/.*\.(csv|xlsx?|ods|sav|json|wav|mp3|m4a|aac|ogg|opus|flac|mp4|jpe?g|png|pdf|docx?)$",
     "Repo public: dữ liệu khảo sát, phỏng vấn thô để ngoài repo."),
]

HANDOFF = r"^\.claude/tv1/handoffs/"
CONTRACTS = r"^packages/nepnha_core/lib/src/(models|ports|result)/"
ROLE_ALLOW = {
    "tv1-tech-lead": [
        r"^\.claude/tv1/(work|reports|handoffs)/",
        r"^packages/nepnha_core/lib/nepnha_core\.dart$",
        CONTRACTS,
        r"^packages/nepnha_core/lib/testing/",
    ],
    "tv1-core-algorithm": [r"^packages/nepnha_core/lib/src/(calendar|gio|family|kinship|ritual|export)/", HANDOFF],
    "tv1-knowledge-engineer": [
        r"^packages/nepnha_core/lib/src/(qa|prompts)/",
        r"^content/(schema/|cards/(tho-cung-to-tien|van-khan|xung-ho|ban-tho|ranh-gioi)/|rituals/)",
        r"^content/(sources|prompts|refusal_terms)\.yaml$",
        r"^content/sources/(tho-cung-to-tien|van-khan|xung-ho|ban-tho|rituals)\.yaml$",
        r"^tools/(?!test/)",
        HANDOFF,
    ],
    "tv1-flutter-developer": [rf"^app/lib/features/({TV1_FEATURES})/", rf"^app/lib/services/{TV1_SERVICES}\.dart$",
                              r"^app/assets/fonts/", HANDOFF],
    "tv1-qa-research": [
        r"^packages/nepnha_core/test/",
        rf"^app/test/features/({TV1_FEATURES})/",
        rf"^app/test/services/{TV1_SERVICES}_test\.dart$",
        r"^tools/test/",
        r"^docs/testing/(acceptance|report-tv2-features)\.md$",
        r"^docs/research/(hypotheses|raw-index)\.md$",
        r"^docs/modules/core-[a-z-]+\.md$",
        r"^\.claude/tv1/reports/",
        HANDOFF,
    ],
}
STORY_EXEMPT = [r"^\.claude/tv1/"]
HUMAN_CONTENT = r"^content/(cards/|rituals/|sources/|sources\.yaml$|prompts\.yaml$|refusal_terms\.yaml$)"

BASH_DENY = [
    (r"\bgit\b[^|;&\n]*?\spush\b", "Không tự push. Người dùng tự push/mở PR."),
    (r"\bgit\b(?:\s+-\S+(?:\s+(?!-)\S+)?)*?\s+(merge(?!-base)|rebase|cherry-pick|commit|tag|am|revert|add|stash|apply|rm|mv|"
     r"switch|checkout|restore|reset|clean|update-ref|config|worktree|filter-branch|replace|notes|gc|prune|submodule|pull|fetch|clone|init)\b",
     "Thao tác git có ghi (add, commit, stash, apply, checkout...) do người dùng làm (ADR-015). Bước 'commit' trong skill thay bằng báo cáo."),
    (r"\bgit\s+branch\s+(?!--list\b|-a\b|-r\b|-v\b|--show-current\b)[\w./-]+", "Tạo/xóa nhánh do người dùng làm (ADR-015)."),
    (r"\bgh\s+(pr\s+(merge|create|close)|release|repo\s+(create|delete)|api\b)", "Không tự mở/merge PR, tạo release hay gọi GitHub API."),
    (r"androidpublisher|play\.googleapis", "Không phát hành Google Play."),
    (r"\bflutter\s+create\b", "Agent TV1 không chạy `flutter create` (khung app thuộc story 1.1 của TV2)."),
    (r"\b(dart|flutter)\s+pub\s+(add|remove|upgrade|downgrade)\b", "Đổi dependency là đổi pubspec: đề xuất cho người dùng."),
    (r"\bsqlite3\b[^|;&]*content\.db", "Không sửa content.db bằng tay."),
    (r"--no-verify\b", "Không bỏ qua hook."),
    (r"\$\(|`", "Không dùng thay lệnh $( ) hoặc `...` (có thể giấu lệnh ghi file)."),
    (r"\bcmd(\.exe)?\s+/[ck]\b", "Agent TV1 không gọi cmd /c."),
    (r"\bln\s+(-[a-z]*s|--symbolic)|\bmklink\b|New-Item[^|;&]*-ItemType\s+(SymbolicLink|Junction|HardLink)|\bfsutil\s+hardlink",
     "Không tạo symlink/junction/hardlink (có thể dùng để vượt guard)."),
    (r"\b(setx|reg\s+(add|delete)|Set-ItemProperty|\[Environment\]::SetEnvironmentVariable)\b", "Không đổi biến môi trường/registry."),
    (r"\b(winget|choco|scoop)\s+(install|uninstall|upgrade)|\bmsiexec\b|Start-Process[^|;&]*-Verb\s+RunAs|\bpip3?\s+install\b|\bnpm\s+(i|install)\s+-g\b",
     "Cài/gỡ phần mềm cần người dùng duyệt."),
    (r"\b(chmod|attrib|icacls|takeown)\b[^|;&]*(guard_scope|audit_scope|\.claude)", "Không đổi quyền file cấu hình agent."),
]
INLINE_INTERP = r"\b(python3?|py|node|deno|ruby|perl|php|bash|sh|zsh)\b[^|;&]*?\s(-c|-e|--eval|-i)\b"
INLINE_WRITE = (r"(open\s*\(|\.write|write_text|write_bytes|writeFile|appendFile|createWriteStream|shutil|"
                r"os\.(remove|unlink|rename|replace|makedirs|mkdir|symlink|link)|unlink|rmtree|>\s*\S|\bs/)")
PROTECTED_TOKENS = (
    rf"(app/lib/(main\.dart|app/|data/|services/(?!{TV1_SERVICES}\.dart))|app/android|app/pubspec|"
    rf"features/({TV2_FEATURES})\b|firebase/|(^|[\s\"'=/])site/|docs/release|docs/modules/app-|"
    r"le-vat|le-tet|questions\.yaml|bmad-output|docs/planning|claude\.md|content\.db|"
    r"\.claude/(agents|settings|tv2|tv1/(guard_scope|audit_scope|team-rules|exceptions|tests|\.gitignore))|"
    r"\.github|google-services|\.jks|\.keystore|key\.properties|\.env\b|\.git/)"
)
SAFE_RUN = (r"^(python3?|py)(\.exe)?(?:\s+-3)?\s+(\"?\$CLAUDE_PROJECT_DIR/|\./)?\.claude/tv1/"
            r"(tests/test_guard\.py|audit_scope\.py)\"?\s*$")
SAFE_BUILD = r"^dart\s+run\s+tools/build_content_db\.dart(\s+[\w./=-]+)*\s*$"
READ_ONLY_CMDS = {"cat", "head", "tail", "less", "more", "grep", "rg", "ls", "find", "wc", "diff", "stat", "file",
                  "sha256sum", "md5sum", "echo", "printf", "pwd", "test", "[", "true", "type", "which", "where",
                  "flutter", "dart", "melos", "jq", "sort", "uniq", "cut", "awk", "tr", "basename", "dirname",
                  "realpath", "readlink", "tree", "du"}
READ_ONLY_GIT = {"status", "diff", "log", "show", "ls-files", "blame", "rev-parse", "branch", "remote", "describe",
                 "grep", "merge-base", "shortlog", "cat-file", "ls-tree"}
WRAPPERS = {"sudo", "env", "command", "exec", "nohup", "time", "xargs", "nice", "timeout", "builtin"}
# Lệnh bị chặn khi đứng ở vị trí lệnh (không chặn khi chỉ là chữ trong grep).
HEAD_DENY = {
    "firebase": "Thao tác Firebase thuộc TV2 và cần người dùng tự chạy.",
    "fastlane": "Không phát hành Google Play.",
    "supply": "Không phát hành Google Play.",
    "eval": "Không dùng eval.",
    "source": "Không nạp script bằng source/.: guard không phân tích được.",
    ".": "Không nạp script bằng source/.: guard không phân tích được.",
    "powershell": "Agent TV1 không gọi PowerShell lồng trong Bash.",
    "pwsh": "Agent TV1 không gọi PowerShell lồng trong Bash.",
}
NESTED_SHELLS = {"bash", "sh", "zsh", "dash"}


class Deny(Exception):
    pass


def deny(msg: str) -> NoReturn:
    raise Deny(msg)


def norm(p: str) -> str:
    return os.path.normcase(os.path.realpath(p))


def project_root(data: dict) -> str:
    return norm(os.environ.get("CLAUDE_PROJECT_DIR") or data.get("cwd") or os.getcwd())


def resolve(path: str, base: str) -> str:
    path = path.strip().strip("\"'")
    if re.match(r"^/[a-zA-Z]/", path):  # /c/foo (Git Bash) -> C:/foo
        path = path[1] + ":" + path[2:]
    return norm(path if os.path.isabs(path) else os.path.join(base, path))


def repo_layout(root: str) -> bool:
    """True khi gốc là repo (chứa Code/), tức .claude/ chưa chuyển vào Code/."""
    return os.path.isdir(os.path.join(root, "code"))


def rel_of(abs_path: str, root: str):
    try:
        if os.path.commonpath([abs_path, root]) != root:
            return None
    except ValueError:
        return None
    rel = os.path.relpath(abs_path, root).replace("\\", "/").lower()
    if rel == ".":
        return ""
    if repo_layout(root):
        if rel == "code":
            return ""
        if rel.startswith("code/"):
            return rel[5:]
        if rel.split("/")[0] in (".claude", ".git", ".github", "readme.md"):
            return rel  # để GLOBAL_DENY / ROLE_ALLOW xử lý đúng thông báo
        return OUTSIDE + rel
    return rel


def unicode_twin(abs_path: str, root: str) -> bool:
    """Đường dẫn nằm ngoài gốc nhưng sau khi chuẩn hóa NFC thì nằm trong gốc."""
    a, r = unicodedata.normalize("NFC", abs_path), unicodedata.normalize("NFC", root)
    try:
        return os.path.commonpath([a, r]) == r
    except ValueError:
        return False


def in_temp(abs_path: str) -> bool:
    return abs_path.startswith(norm(tempfile.gettempdir()) + os.sep)


def load_json(root: str, *parts):
    f = os.path.join(root, *parts)
    if not os.path.exists(f):
        return None
    with open(f, encoding="utf-8-sig") as fh:  # PowerShell 5.1 `Out-File -Encoding utf8` ghi kèm BOM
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
    return bool(story) and (sid == story or sid.startswith(story + "."))


def exception_for(agent: str, rel: str, root: str, active):
    exc = load_json(root, ".claude", "tv1", "exceptions.json") or {}
    today = datetime.date.today().isoformat()
    for code, e in (exc.get("exceptions") or {}).items():
        if e.get("status") != "approved" or not str(e.get("approval_evidence", "")).strip():
            continue
        if e.get("human_only") or e.get("agent") != agent or not story_matches(active, str(e.get("story", ""))):
            continue
        if str(e.get("expires", "")).strip() and today > str(e["expires"]).strip():
            continue
        if rel in [clean_prefix(p) for p in e.get("paths", [])]:
            return code
    return None


def dir_parent_of_allowed(rel: str, agent: str) -> bool:
    return any(p.lstrip("^").startswith(rel + "/") for p in ROLE_ALLOW[agent])


def check_path(agent: str, abs_path: str, root: str, *, is_dir: bool = False, from_bash: bool = False) -> None:
    rel = rel_of(abs_path, root)
    if rel is None:
        if unicode_twin(abs_path, root):
            deny(f"'{abs_path}' chỉ khác thư mục repo ở dạng Unicode (NFC/NFD). Windows coi đó là thư mục khác, "
                 "ghi vào sẽ tạo bản sao ma. Dùng đường dẫn tương đối, hoặc đường dẫn ngắn 8.3 của repo.")
        if in_temp(abs_path):
            return
        deny(f"'{abs_path}' nằm ngoài repo. Chỉ ghi trong repo hoặc thư mục tạm.")
    if rel == "":
        deny("Không được thao tác trên chính thư mục gốc.")
    if rel.startswith(OUTSIDE):
        deny(f"{rel[len(OUTSIDE):]}: nằm ngoài Code/. Agent TV1 chỉ ghi trong Code/ và .claude/tv1/.")
    probe = rel + "/" if is_dir else rel
    active = load_json(root, ".claude", "tv1", "work", "active-story.json")

    code = None if is_dir else exception_for(agent, rel, root, active)
    if code:
        if from_bash:
            deny(f"{rel}: ngoại lệ {code} chỉ áp dụng cho công cụ Write/Edit, không qua shell.")
    else:
        for pat, msg in GLOBAL_DENY:
            if re.search(pat, probe):
                deny(f"{rel}: {msg}")
        if not any(re.search(p, probe) for p in ROLE_ALLOW[agent]):
            if is_dir and dir_parent_of_allowed(rel, agent):
                return  # tạo thư mục cha của vùng được phép
            deny(f"{rel}: ngoài vùng vai trò của {agent}. Báo tv1-tech-lead để giao đúng agent.")
        if re.search(CONTRACTS, probe) and not story_matches(active, "1.2"):
            deny(f"{rel}: hợp đồng lõi (models/ports/result) sau story 1.2 chỉ sửa khi có ngoại lệ được TV1 và TV2 duyệt.")
        if any(re.search(p, probe) for p in STORY_EXEMPT):
            return

    if not active:
        deny("Chưa có story đang mở (.claude/tv1/work/active-story.json). tv1-tech-lead phải mở story sau khi người dùng duyệt kế hoạch.")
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
        deny(f"{rel}: đồng thời được giao cho {', '.join(others)}. Một file chỉ một agent ghi; tv1-tech-lead sửa phân công.")
    if re.search(HUMAN_CONTENT, rel) and os.path.exists(abs_path):
        deny(f"{rel}: nội dung phong tục do người soạn; agent chỉ được tạo file khung mới, không sửa file đã có.")


# ---------------- Bash ----------------
def split_segments(text: str):
    """Tách lệnh theo ; && || | xuống dòng, không tách bên trong dấu nháy."""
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
            segs.append("".join(buf))
            buf = []
            i += 2
            continue
        elif c in (";", "|", "\n", "&"):
            segs.append("".join(buf))
            buf = []
        else:
            buf.append(c)
        i += 1
    segs.append("".join(buf))
    return segs


REDIR = re.compile(r"(?<![0-9&<>])(?:&?>>?|>\|)\s*(\"[^\"]+\"|'[^']+'|[^\s;|&<>]+)")


def mask_quotes(seg: str) -> str:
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
    """(file đích ghi, thư mục tạo) của một lệnh đã tách token."""
    if not tokens:
        return [], []
    cmd = os.path.basename(tokens[0]).lower()
    args = [t for t in tokens[1:] if not t.startswith("-")]
    files, dirs = [], []
    if cmd in ("cp", "mv", "install", "rsync", "scp") and args:
        files.append(args[-1])
        if cmd == "mv":
            files.extend(args[:-1])
    elif cmd in ("rm", "touch", "truncate", "tee", "shred"):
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
        extracting = cmd in ("unzip", "7z") or any(t == "--extract" or (t.startswith("-") and "x" in t) or t[:1] == "x"
                                                    for t in tokens[1:2]) or "--extract" in tokens
        target = None
        for i, t in enumerate(tokens):
            if t in ("-d", "-C", "--directory") and i + 1 < len(tokens):
                target = tokens[i + 1]
            elif t.startswith("--directory="):
                target = t.split("=", 1)[1]
        if extracting and target is None:
            deny(f"{cmd}: giải nén phải ghi rõ thư mục đích (-C hoặc -d).")
        if target:
            dirs.append(target)
    return files, dirs


def check_dart_format(tokens, agent, root, base):
    """dart format / dart fix phải chỉ rõ file hoặc thư mục, mỗi đích kiểm như Write."""
    if len(tokens) < 2 or tokens[0] not in ("dart", "flutter") or tokens[1] not in ("format", "fix"):
        return
    if tokens[1] == "fix" and not any(t == "--apply" for t in tokens):
        return  # dart fix --dry-run chỉ đọc
    paths = [t for t in tokens[2:] if not t.startswith("-")]
    if not paths or any(p in (".", "./", "..") for p in paths):
        deny(f"{tokens[0]} {tokens[1]}: phải chỉ rõ file/thư mục của mình, không chạy trên cả cây (sẽ sửa file của TV2).")
    for p in paths:
        target = resolve(p, base)
        is_dir = os.path.isdir(target) or not os.path.splitext(p)[1]
        check_path(agent, target, root, is_dir=is_dir, from_bash=True)


def check_bash(agent: str, cmd: str, data: dict) -> None:
    text = cmd.replace("\\", "/")
    for pat, msg in BASH_DENY:
        if re.search(pat, text, re.IGNORECASE):
            deny(msg)
    if re.search(INLINE_INTERP, text, re.IGNORECASE) and re.search(INLINE_WRITE, text, re.IGNORECASE):
        deny("Interpreter inline có thao tác ghi file. Dùng công cụ Write/Edit trong phạm vi được giao.")

    root = project_root(data)
    base = norm(data.get("cwd") or root)
    for seg in split_segments(text):
        seg = seg.strip()
        if not seg:
            continue
        for tgt in find_redirect_targets(seg):
            if tgt in ("/dev/null", "nul", "NUL") or tgt.startswith("&"):
                continue
            if re.search(r"[$*?{]", tgt):
                deny(f"Đích ghi '{tgt}' có biến/ký tự đại diện; dùng đường dẫn tường minh.")
            check_path(agent, resolve(tgt, base), root, from_bash=True)
        try:
            masked = mask_quotes(seg)
            spans = [m.span() for m in REDIR.finditer(masked)]
            no_redir = "".join(ch if not any(a <= i < b for a, b in spans) else " " for i, ch in enumerate(seg))
            tokens = shlex.split(no_redir, posix=True)
        except ValueError:
            deny("Không phân tích được lệnh shell (dấu nháy lệch).")
        while tokens and re.match(r"^\w+=", tokens[0]):  # VAR=x cmd
            tokens = tokens[1:]
        head = os.path.basename(tokens[0]).lower().removesuffix(".exe") if tokens else ""
        if head in WRAPPERS:
            deny(f"Không dùng '{tokens[0]}' để bọc lệnh.")
        if head == "npx" and len(tokens) > 1:
            head = os.path.basename(tokens[1]).lower()
        if head in HEAD_DENY:
            deny(HEAD_DENY[head])
        if head in NESTED_SHELLS and any(re.match(r"^-[a-z]*c", t) for t in tokens[1:]):
            deny("Không lồng shell (bash -c, sh -c): guard không phân tích được lệnh bên trong.")
        if tokens and tokens[0] == "cd":
            base = resolve(tokens[1], base) if len(tokens) > 1 else root
            continue
        files, dirs = write_targets(tokens)
        for t in files + dirs:
            if re.search(r"[$*?{]", t):
                deny(f"Đích ghi '{t}' có biến/ký tự đại diện; dùng đường dẫn tường minh.")
        for t in files:
            check_path(agent, resolve(t, base), root, from_bash=True)
        for t in dirs:
            check_path(agent, resolve(t, base), root, is_dir=True, from_bash=True)
        check_dart_format(tokens, agent, root, base)
        if re.match(SAFE_RUN, seg, re.IGNORECASE):
            continue
        if agent == "tv1-knowledge-engineer" and re.match(SAFE_BUILD, seg):
            continue
        if tokens and re.search(PROTECTED_TOKENS, seg, re.IGNORECASE):
            head = os.path.basename(tokens[0]).lower()
            ok = head in READ_ONLY_CMDS and not re.search(r"-delete\b|-exec\b|-i\b", seg)
            if head in ("dart", "flutter", "melos") and any(t in ("format", "fix", "create", "clean", "exec", "run", "pub", "build")
                                                            for t in tokens[1:]):
                ok = False
            if head == "git":
                ok = len(tokens) > 1 and tokens[1] in READ_ONLY_GIT
            if not ok:
                deny("Lệnh shell chạm vùng được bảo vệ mà không phải lệnh chỉ đọc.")


def check_agent_call(agent: str, inp: dict) -> None:
    sub = str(inp.get("subagent_type") or "").strip()
    if agent != "tv1-tech-lead":
        deny("Chỉ tv1-tech-lead được gọi agent khác.")
    if sub not in LEAD_MAY_CALL:
        deny(f"tv1-tech-lead chỉ được gọi {', '.join(sorted(LEAD_MAY_CALL))}; không dùng '{sub or 'mặc định'}' (agent không có guard).")


def main() -> int:
    reconfigure = getattr(sys.stderr, "reconfigure", None)
    if reconfigure:
        reconfigure(encoding="utf-8")  # console Windows mặc định cp1258
    try:
        agent = sys.argv[1] if len(sys.argv) > 1 else ""
        if agent not in AGENTS:
            deny(f"Tên agent không hợp lệ cho guard TV1: '{agent}'.")
        raw = sys.stdin.buffer.read().decode("utf-8", "replace")
        data = json.loads(raw or "{}")
        tool = data.get("tool_name", "")
        inp = data.get("tool_input", {}) or {}
        if tool in ("Write", "Edit", "MultiEdit", "NotebookEdit"):
            path = inp.get("file_path") or inp.get("notebook_path") or ""
            if not path:
                deny("Không xác định được file đích.")
            root = project_root(data)
            check_path(agent, resolve(path, root), root)
        elif tool == "Bash":
            check_bash(agent, inp.get("command", ""), data)
        elif tool == "PowerShell":
            deny("Agent TV1 dùng Bash (Git Bash); lệnh PowerShell không qua được bộ phân tích của guard.")
        elif tool in ("Agent", "Task"):
            check_agent_call(agent, inp)
        return 0
    except Deny as d:
        sys.stderr.write("[TV1 guard] CHẶN: " + str(d) + "\n")
        return 2
    except Exception as exc:  # fail-closed
        sys.stderr.write(f"[TV1 guard] CHẶN: lỗi guard ({type(exc).__name__}: {exc}); chặn để an toàn.\n")
        return 2


if __name__ == "__main__":
    sys.exit(main())
