#!/usr/bin/env python3
"""Collect repository evidence and regenerate the same status in Markdown and HTML."""
from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from html import escape
from html.parser import HTMLParser
from pathlib import Path
import argparse
import re
import subprocess

ROOT = Path(__file__).resolve().parents[2]
REPO_URL = "https://github.com/codyssey-prj-games/game_logis"
BOT_SUBJECT = "chore: refresh generated project status"
START = "<!-- PROJECT_STATUS:START -->"
END = "<!-- PROJECT_STATUS:END -->"
KST = timezone(timedelta(hours=9))


@dataclass(frozen=True)
class Screen:
    label: str
    plan_ids: tuple[str, ...]
    design_folder: str
    scene_names: tuple[str, ...]
    core: bool = False


# Screen identifiers are the approved 12 groups. Alternate actual scene names can
# be added when the engine changes its naming convention.
SCREENS = (
    Screen("#1 타이틀", ("screen-1",), "Intro", ("title", "intro")),
    Screen("#2 로비", ("screen-2",), "Lobby", ("lobby",)),
    Screen("#2-1 사원증", ("screen-2-1",), "IdCard", ("badge", "idcard")),
    Screen("#2-2 락커룸", ("screen-2-2",), "Locker", ("locker", "equipment")),
    Screen("#2-3 근무 브리핑", ("screen-2-3",), "Briefing", ("brief", "briefing")),
    Screen("#2-4 탕비실", ("screen-2-4",), "Pantry", ("pantry",)),
    Screen("#2-5 랭킹", ("screen-2-5",), "Ranking", ("ranking", "rankings")),
    Screen("#3 물류대통", ("screen-3",), "GrowthTree", ("growth", "growthtree")),
    Screen("#4 출고", ("screen-4",), "Outbound", ("outbound", "outboundscene"), True),
    Screen("#5 분류", ("screen-5",), "Sorting", ("sorting", "sortingscene"), True),
    Screen("공용 일시정지", ("shift-38",), "Pause", ("pause", "pausescene", "pausemenu"), True),
    Screen("#6 근무 결과", ("shift-33", "shift-39"), "Result", ("result", "results", "resultscene"), True),
)
ROLES = (
    ("기획", "Plan"),
    ("디자인", "Design"),
    ("엔진", "engine"),
    ("API/DB", "api"),
)
NOTE = (
    "자동 집계는 Git에 포함된 파일·화면 ID·라우팅 코드의 정적 증거를 사용한다. "
    "디자인 납품 승인, 씬 실행/연결, 실제 서버 배포·테스트, 게임 로직의 정합성 및 출시 완성도는 별도 검증한다. "
    "화면이나 API 구조가 변경되면 측정 기준을 함께 갱신한다."
)


def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args], text=True, encoding="utf-8")


@dataclass(frozen=True)
class Commit:
    sha: str
    date: str
    author: str
    subject: str
    files: tuple[str, ...] = ()


def latest_commit(root, folder=None):
    args = ["log", "-1", "--format=%H%x00%cI%x00%an%x00%s", "--invert-grep",
            f"--grep=^{BOT_SUBJECT}$"]
    if folder:
        args.extend(["--", folder + "/"])
    result = git(root, *args).strip()
    if not result:
        return None
    sha, date, author, subject = result.split("\0", 3)
    date = datetime.fromisoformat(date).astimezone(KST).strftime("%Y-%m-%d %H:%M KST")
    changed = git(root, "diff-tree", "--root", "-m", "--first-parent", "--no-commit-id",
                  "--name-only", "-r", "-z", sha, "--", folder + "/" if folder else ".")
    files = tuple(dict.fromkeys(path for path in changed.split("\0") if path))
    return Commit(sha, date, author, subject, files)


class PlanSections(HTMLParser):
    def __init__(self):
        super().__init__()
        self.ids = set()

    def handle_starttag(self, tag, attrs):
        if tag in ("section", "article"):
            identifier = dict(attrs).get("id")
            if identifier:
                self.ids.add(identifier)


def documented_routes(text):
    routes = set()
    method = None
    for line in text.splitlines():
        if line.startswith("### "):
            match = re.search(r"\b(GET|POST)\b", line)
            method = match.group(1) if match else None
        elif method and line.startswith("|"):
            cells = line.split("|")
            if len(cells) > 2:
                for path in re.findall(r"`(/[^ `]+)`", cells[2]):
                    routes.add((method, "/v1" + path.split("?")[0] if not path.startswith("/v1/") else path.split("?")[0]))
    return routes


def declared_routes(text):
    """Detect the method guards and route cases in the present Worker dispatcher.

    This is a source-code coverage measure, not an execution or API health test.
    A new routing architecture must update this detection rule.
    """
    routes = set(re.findall(
        r'request\.method\s*===\s*["\'](GET|POST)["\']\s*&&\s*path\s*===\s*["\'](/v1/[^"\']+)["\']',
        text,
    ))
    get_start = re.search(r'if\s*\(\s*request\.method\s*===\s*["\']GET["\']\s*\)\s*\{', text)
    post_start = re.search(r'if\s*\(\s*env\.TRIAL_MODE\s*!==', text[get_start.end():]) if get_start else None
    if not get_start or not post_start:
        return routes, False
    split = get_start.end() + post_start.start()
    for method, block in (("GET", text[get_start.end():split]), ("POST", text[split:])):
        routes.update((method, path) for path in re.findall(r'case\s+["\'](/v1/[^"\']+)["\']\s*:', block))
    get_block, post_block = text[get_start.end():split], text[split:]
    if re.search(r'shiftMatch\s*&&\s*!shiftMatch\s*\[2\]', get_block):
        routes.add(("GET", "/v1/shifts/{id}"))
    if re.search(r'shiftMatch\s*&&\s*shiftMatch\s*\[2\]\s*===\s*["\']result["\']', get_block):
        routes.add(("GET", "/v1/shifts/{id}/result"))
    if re.search(r'path\.startsWith\(\s*["\']/v1/operations/["\']\s*\)', get_block):
        routes.add(("GET", "/v1/operations/{key}"))
    shift_route = re.search(r'const\s+shiftMatch\s*=\s*path\.match\([^\n]+', text)
    if shift_route:
        for action in re.findall(r'case\s+["\']([a-z_]+)["\']\s*:', post_block):
            if re.search(r"\b" + re.escape(action) + r"\b", shift_route.group(0)):
                routes.add(("POST", f"/v1/shifts/{{id}}/{action}"))
    return routes, True


@dataclass(frozen=True)
class ScreenStatus:
    screen: Screen
    planned: bool
    originals: int
    imported: int
    scene_file: str | None


@dataclass(frozen=True)
class Metric:
    name: str
    complete: int
    total: int
    detail: str
    measurable: bool = True

    @property
    def percentage(self):
        return 100 * self.complete / self.total if self.measurable and self.total else None

    @property
    def label(self):
        value = self.percentage
        return "측정 필요" if value is None else f"{value:.1f}".removesuffix(".0") + "%"

    @property
    def fraction(self):
        return f"{self.complete}/{self.total}" if self.measurable and self.total else "—"


@dataclass(frozen=True)
class Status:
    source: Commit
    roles: tuple[tuple[str, str, Commit | None], ...]
    metrics: tuple[Metric, ...]
    screens: tuple[ScreenStatus, ...]


def collect(root):
    tracked = set(git(root, "ls-files", "-z").split("\0"))
    tracked.discard("")
    # Only tracked source files present in this checkout count as evidence.
    present = {name for name in tracked if (root / name).is_file()}
    original_png = {name.removeprefix("Design/") for name in present
                    if name.startswith("Design/") and name.lower().endswith(".png")}
    engine_webp = {name.removeprefix("engine/assets/") for name in present
                   if name.startswith("engine/assets/") and name.lower().endswith(".webp")}
    matched = {name for name in original_png if str(Path(name).with_suffix(".webp")) in engine_webp}
    scenes = {}
    for path in sorted(present):
        if path.startswith("engine/scenes/") and path.lower().endswith(".tscn"):
            scenes[re.sub("[^a-z0-9]", "", Path(path).stem.lower())] = path
    plan = PlanSections()
    if "Plan/index.html" in present:
        plan.feed((root / "Plan/index.html").read_text(encoding="utf-8"))
    screens = []
    for screen in SCREENS:
        base = screen.design_folder + "/"
        screens.append(ScreenStatus(
            screen, all(identifier in plan.ids for identifier in screen.plan_ids),
            sum(path.startswith(base) for path in original_png),
            sum(path.startswith(base) for path in matched),
            next((scenes[name] for name in screen.scene_names if name in scenes), None),
        ))
    expected = documented_routes((root / "api/docs/README.md").read_text(encoding="utf-8")) if "api/docs/README.md" in present else set()
    actual, reliable = declared_routes((root / "api/src/index.ts").read_text(encoding="utf-8")) if "api/src/index.ts" in present else (set(), False)
    tables = set()
    for name in sorted(present):
        if name.startswith("api/migrations/") and name.endswith(".sql"):
            tables.update(re.findall(r"\bCREATE\s+TABLE\s+(?:IF\s+NOT\s+EXISTS\s+)?([A-Za-z_][\w]*)",
                                     (root / name).read_text(encoding="utf-8"), re.I))
    mapped_originals = sum(row.originals for row in screens)
    design_detail = f"원본 PNG {len(original_png)}개 · 12개 지정 폴더에 파일 존재 여부"
    if mapped_originals != len(original_png):
        design_detail += f" · 미매핑 폴더 PNG {len(original_png) - mapped_originals}개"
    metrics = (
        Metric("기획 화면 규칙 기재", sum(row.planned for row in screens), len(SCREENS), "Plan HTML의 지정 화면/공용 규칙 ID 존재 여부"),
        Metric("디자인 원본 화면군", sum(row.originals > 0 for row in screens), len(SCREENS), design_detail),
        Metric("엔진 에셋 이관", len(matched), len(original_png), f"Design PNG와 engine WebP의 동일 상대 경로·파일명 · {len(original_png)-len(matched)}개 남음"),
        Metric("엔진 화면 씬", sum(row.scene_file is not None for row in screens), len(SCREENS), "지정 .tscn 파일 존재 · 실제 화면 진입 및 동작은 별도"),
        Metric("메인게임 핵심 씬", sum(row.scene_file is not None and row.screen.core for row in screens), sum(screen.core for screen in SCREENS), "분류·출고·정지·정산 씬 파일 존재"),
        Metric("API 계약 경로 감지", len(expected & actual), len(expected), f"문서 GET/POST 대비 Worker 라우팅 코드 · D1 CREATE TABLE 선언 {len(tables)}개"
               + ("" if reliable else " · 디스패처 검출 기준 확인 필요"), reliable),
    )
    source = latest_commit(root)
    if source is None:
        raise ValueError("No source commit found")
    return Status(source, tuple((name, folder, latest_commit(root, folder)) for name, folder in ROLES), metrics, tuple(screens))


def markdown_text(value):
    return escape(value, quote=False).replace("|", r"\|").replace("[", r"\[").replace("]", r"\]").replace("`", r"\`").replace("\n", " ")


def commit_link(commit, html=False):
    url = f"{REPO_URL}/commit/{commit.sha}"
    return f'<a href="{url}">{commit.sha[:7]}</a>' if html else f"[{commit.sha[:7]}]({url})"


def bar(metric, width=20):
    value = metric.percentage
    if value is None:
        return "—"
    filled = round(width * value / 100)
    return "█" * filled + "░" * (width - filled)


def role_progress(status, folder):
    plan, design, assets, scenes, core, api = status.metrics
    metrics = {"Plan": (plan,), "Design": (design,), "engine": (assets, scenes, core), "api": (api,)}[folder]
    return " · ".join(f"{metric.name} {metric.fraction} ({metric.label})" for metric in metrics)


def recent_files(commit, folder):
    names = [path.removeprefix(folder + "/") for path in commit.files]
    if not names:
        return "—"
    suffix = f" 외 {len(names)-2}개" if len(names) > 2 else ""
    return ", ".join(names[:2]) + suffix


def render_markdown(status):
    lines = ["## 1. 진행률 대시보드 · 자동 갱신",
             "", f"**집계 기준** · main {commit_link(status.source)} · {status.source.date} · {markdown_text(status.source.subject)}",
             "", "### 역할별 최근 작업", "",
             "| 역할 | 최근 변경 | 주요 변경 파일 | 진척도 |",
             "|---|---|---|---|"]
    for name, folder, commit in status.roles:
        change = f"{commit_link(commit)} · {commit.date}<br>{markdown_text(commit.author)} · {markdown_text(commit.subject)}" if commit else "기록 없음"
        files = markdown_text(recent_files(commit, folder)) if commit else "—"
        lines.append(f"| {name} | {change} | {files} | {markdown_text(role_progress(status, folder))} |")
    lines.extend(["", "### 자동 집계 지표", "",
                  "| 지표 | 진행 그래프 | 수치 | 측정 기준 |", "|---|---|---:|---|"])
    for metric in status.metrics:
        lines.append(f"| {metric.name} | `{bar(metric)}` | **{metric.label}** ({metric.fraction}) | {metric.detail} |")
    lines.extend(["", "### 화면별 파일 현황", "", "| 화면 | 기획 HTML | 디자인→엔진 에셋 | 엔진 씬 파일 |", "|---|---|---:|---|"])
    for row in status.screens:
        assets = Metric("", row.imported, row.originals, "")
        lines.append(f"| {row.screen.label} | {'✅ 기재' if row.planned else '⏳ 확인 필요'} | `{bar(assets, 8)}` {assets.fraction} | "
                     + (f"[✅ 존재]({row.scene_file})" if row.scene_file else "⏳ 미검출") + " |")
    lines.extend(["", f"> {NOTE}", "", "기준은 [자동 집계 규칙](.github/scripts/update_project_status.py)에서 관리한다."])
    return "\n".join(lines)


def render_html(status):
    lines = ['<section id="progress">',
             '<div class="section-head"><h2>개발 진행률</h2><span class="muted">main 푸시 자동 갱신</span></div>',
             f'<p class="small-note">집계 기준 {commit_link(status.source, True)} · {escape(status.source.date)} · {escape(status.source.subject)}</p>',
             '<div class="grid">']
    for metric in status.metrics:
        value = metric.percentage
        kind = "blocked" if value == 0 else "done" if value == 100 else "progress"
        meter = (f'<div class="meter" role="progressbar" aria-valuenow="{metric.complete}" aria-valuemin="0" aria-valuemax="{metric.total}" aria-label="{escape(metric.name)}"><i style="width:{value:.4f}%"></i></div>'
                 if value is not None else '<div class="meter"></div>')
        lines.extend([f'<article class="metric {kind}"><h3>{escape(metric.name)}</h3>',
                      f'<div class="metric-value">{escape(metric.label)} <small>{metric.fraction}</small></div>',
                      meter, f'<p>{escape(metric.detail)}</p></article>'])
    lines.extend(["</div>", f'<p class="small-note">{escape(NOTE)}</p>', "</section>",
                  '<section class="section" id="roles"><div class="section-head"><h2>역할별 최근 작업</h2><span class="muted">역할 디렉토리의 마지막 커밋</span></div>',
                  '<div class="table-wrap"><table><thead><tr><th>역할</th><th>최근 변경</th><th>주요 변경 파일</th><th>진척도</th></tr></thead><tbody>'])
    for name, folder, commit in status.roles:
        change = f'{commit_link(commit, True)} · {escape(commit.date)}<br><strong>{escape(commit.author)}</strong> · {escape(commit.subject)}' if commit else "기록 없음"
        files = escape(recent_files(commit, folder)) if commit else "—"
        lines.append(f'<tr><th scope="row">{escape(name)}</th><td>{change}</td><td>{files}</td><td>{escape(role_progress(status, folder))}</td></tr>')
    lines.extend(["</tbody></table></div></section>",
                  '<section class="section" id="screens"><div class="section-head"><h2>화면별 파일 현황</h2><span class="muted">기획 · 디자인 · 엔진</span></div>',
                  '<div class="table-wrap"><table><thead><tr><th>화면</th><th>기획 HTML</th><th>디자인 → 엔진 에셋</th><th>엔진 씬 파일</th></tr></thead><tbody>'])
    for row in status.screens:
        assets = Metric("", row.imported, row.originals, "")
        scan = f'<span class="pill {"blue" if row.planned else "yellow"}">{"기재" if row.planned else "확인 필요"}</span>'
        scene = (f'<a class="pill blue" href="{REPO_URL}/blob/main/{escape(row.scene_file)}">존재</a>' if row.scene_file else '<span class="pill red">미검출</span>')
        lines.append(f'<tr><th scope="row">{escape(row.screen.label)}</th><td>{scan}</td><td class="asset"><div class="asset-meter"><i style="width:{assets.percentage or 0:.4f}%"></i></div>{assets.fraction}</td><td>{scene}</td></tr>')
    lines.extend(["</tbody></table></div></section>"])
    return "\n".join(lines)


def replace_region(text, generated):
    pattern = re.compile(re.escape(START) + r".*?" + re.escape(END), re.S)
    if text.count(START) != 1 or text.count(END) != 1:
        raise ValueError("Expected exactly one project status marker pair")
    result, count = pattern.subn(lambda _: START + "\n" + generated + "\n" + END, text)
    if count != 1:
        raise ValueError("Project status markers are out of order")
    return result


def update(root, check=False):
    snapshot = collect(root)
    changes = []
    for name, renderer in (("README.md", render_markdown), ("dashboard.html", render_html)):
        path = root / name
        before = path.read_text(encoding="utf-8")
        after = replace_region(before, renderer(snapshot))
        if before != after:
            changes.append((path, after))
    if check and changes:
        raise SystemExit("Generated status differs: " + ", ".join(path.name for path, _ in changes))
    for path, contents in changes:
        path.write_text(contents, encoding="utf-8")
    print(f"Source {snapshot.source.sha[:7]} · " + " · ".join(f"{m.name} {m.fraction}" for m in snapshot.metrics))
    return snapshot


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Check without modifying generated files")
    args = parser.parse_args()
    update(ROOT, args.check)


if __name__ == "__main__":
    main()
