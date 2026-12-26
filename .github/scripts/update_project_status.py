#!/usr/bin/env python3
"""Collect repository evidence and regenerate the same status in Markdown and HTML."""
from __future__ import annotations

from dataclasses import dataclass
from datetime import date, datetime, timedelta, timezone
from html import escape
from html.parser import HTMLParser
from pathlib import Path
import argparse
import json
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
    progress: dict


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
    # 일시정지는 별도 씬 없이 모든 근무 화면 위에 덮는 스크립트로 구현한다.
    if "engine/scripts/pause_overlay.gd" in present:
        scenes.setdefault("pause", "engine/scripts/pause_overlay.gd")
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
        Metric("엔진 화면 씬", sum(row.scene_file is not None for row in screens), len(SCREENS), "지정 화면 파일(.tscn 또는 일시정지 스크립트) 존재 · 서버 연결 전 시험판"),
        Metric("메인게임 핵심 씬", sum(row.scene_file is not None and row.screen.core for row in screens), sum(screen.core for screen in SCREENS), "분류·출고·정지·정산 씬 파일 존재"),
        Metric("API 계약 경로 감지", len(expected & actual), len(expected), f"문서 GET/POST 대비 Worker 라우팅 코드 · D1 CREATE TABLE 선언 {len(tables)}개"
               + ("" if reliable else " · 디스패처 검출 기준 확인 필요"), reliable),
    )
    source = latest_commit(root)
    if source is None:
        raise ValueError("No source commit found")
    return Status(source, tuple((name, folder, latest_commit(root, folder)) for name, folder in ROLES), metrics, tuple(screens), load_progress(root, present))


def load_progress(root, present):
    name = "doc_for_ai/progress.json"
    return json.loads((root / name).read_text(encoding="utf-8")) if name in present else {"areas": [], "schedule": []}


def area_bars(status):
    """분야별 막대. metric은 자동 집계 지표, items는 사람이 확인하는 목록이다."""
    metrics = {metric.name: metric for metric in status.metrics}
    for area in status.progress["areas"]:
        bars = []
        for spec in area["bars"]:
            if "metric" in spec:
                source = metrics[spec["metric"]]
                bars.append((Metric(spec["label"], source.complete, source.total, source.detail, source.measurable), ()))
            else:
                items = tuple((text, bool(done)) for text, done in spec["items"])
                bars.append((Metric(spec["label"], sum(done for _, done in items), len(items), ""), items))
        yield area["name"], bars


def day(value):
    return date.fromisoformat(value) if value else None


def schedule_state(row, today):
    """계획 대비 상태. 계획일이 없으면 실제 상태만 알린다."""
    start, end, planned_start, planned_end = (day(row[key]) for key in ("start", "end", "plan_start", "plan_end"))
    if end:
        if not planned_end:
            return "done", "✓ 완료"
        late = (end - planned_end).days
        if late > 0:
            return "late", f"✓ {late}일 늦게 완료"
        return "done", f"✓ {-late}일 빨리 완료" if late else "✓ 계획대로 완료"
    if planned_end and planned_end < today:
        return "late", f"! {(today - planned_end).days}일 지연"
    if start:
        return "doing", "▶ 진행 중"
    if planned_start and planned_start < today:
        return "late", f"! 시작 {(today - planned_start).days}일 지연"
    return "todo", "○ 대기" if row.get("plan_note") else "○ 시작 전"


def schedule_summary(rows, today):
    planned = [row for row in rows if row["plan_end"]]
    unplanned = sum(not row["plan_end"] and not row["end"] and not row.get("plan_note") for row in rows)
    late = sum(schedule_state(row, today)[0] == "late" for row in planned)
    text = (f"계획일이 있는 {len(planned)}단계 중 {sum(bool(row['end']) for row in planned)}단계를 마쳤고, "
            + (f"{late}단계가 늦었습니다." if late else "늦은 단계는 없습니다.")) if planned else "계획일이 있는 단계가 없습니다."
    waiting = sum(not row["plan_end"] and not row["start"] and not row["end"] and bool(row.get("plan_note")) for row in rows)
    return (text + (f" 순서만 정하고 날짜는 아직인 단계가 {waiting}개입니다." if waiting else "")
            + (f" 날짜를 정해야 할 단계가 {unplanned}개 남았습니다." if unplanned else ""))


def schedule_group(row):
    return "끝난 일" if row["end"] else "지금 하는 일" if row["start"] else "앞으로 할 일"


def plan_text(row):
    return period(row["plan_start"], row["plan_end"]) or row.get("plan_note") or ("기록 없음" if row["end"] else "날짜 미정")


def short(value):
    return f"{day(value).month}/{day(value).day}" if value else "미입력"


def period(start, end):
    if not start and not end:
        return ""
    if start and not end:
        return f"{short(start)} ~"
    if end and not start:
        return f"~ {short(end)}"
    return short(end) if start in (None, end) else f"{short(start)} ~ {short(end)}"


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
             ""]
    if status.progress["areas"]:
        links = [f"{x['text']} [{x['label']}]({x['md']})" for x in status.progress.get("links", [])]
        lines.extend(["### 분야별 진행", "", " ".join([status.progress.get("summary", ""), *links]), "", "| 분야 | 항목 | 진행 | 남은 항목 |", "|---|---|---|---|"])
        for name, bars in area_bars(status):
            for metric, items in bars:
                lines.append(f"| {name} | {metric.name} | `{bar(metric, 10)}` {metric.fraction} | {', '.join(text for text, done in items if not done) or '-'} |")
        lines.extend(["", "막대는 끝난 항목 수이며 작업량이나 완성도를 뜻하지 않는다.", ""])
    rows = status.progress["schedule"]
    if rows:
        today = date.fromisoformat(status.source.date[:10])
        lines.extend(["### 일정", "", schedule_summary(rows, today) + (f" 계획일은 [{status.progress['schedule_source']['label']}]({status.progress['schedule_source']['url']}) 기준이다." if status.progress.get("schedule_source") else "") + (" " + status.progress["schedule_note"] if status.progress.get("schedule_note") else ""), "",
                      "| 순서 | 단계 | 담당 | 계획 | 실제 | 상태 |", "|---:|---|---|---|---|---|"])
        for number, row in enumerate(rows, 1):
            lines.append(f"| {number} | {row['name']} | {row['owner']} | {plan_text(row)} | {period(row['start'], row['end']) or '-'} | {schedule_state(row, today)[1]} |")
        lines.append("")
    lines.extend(["### 역할별 최근 작업", "",
             "| 역할 | 최근 변경 | 주요 변경 파일 | 진척도 |",
             "|---|---|---|---|"])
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


def render_areas_html(status):
    lines = ['<section id="progress" data-tab="now">',
             f'<p class="headline">{escape(status.progress.get("summary", ""))}</p>',
             *(f'<p class="plan-line" style="margin-bottom:12px"><b>결정 완료</b> {escape(x["text"])} <a href="{escape(x["html"])}">{escape(x["label"])}</a></p>' for x in status.progress.get("links", [])),
             '<div class="areas">']
    for name, bars in area_bars(status):
        lines.append(f'<article class="area"><h3>{escape(name)}</h3>')
        for metric, items in bars:
            value = metric.percentage
            lines.append(f'<div class="bar-row"><span>{escape(metric.name)}</span><b>{metric.fraction}</b>'
                         f'<div class="meter" role="progressbar" aria-valuenow="{metric.complete}" aria-valuemin="0" aria-valuemax="{metric.total}" aria-label="{escape(metric.name)}"><i style="width:{value or 0:.1f}%"></i></div></div>')
        left = [text for metric, items in bars for text, done in items if not done]
        lines.append(f'<details><summary>남은 항목 {len(left)}개</summary><p>{escape(", ".join(left))}</p></details>' if left
                     else '<p class="muted">파일 기준으로 모두 완료</p>')
        lines.append("</article>")
    rows = status.progress["schedule"]
    if rows:
        lines.append("</div>")
        lines.append(f'<p class="plan-line"><b>일정</b> {escape(schedule_summary(rows, date.fromisoformat(status.source.date[:10])))} <a href="#schedule">일정 보기</a></p><div>')
    lines.extend(["</div>", f'<p class="small-note">막대는 끝난 항목 수입니다. 작업량이나 완성도를 뜻하지 않습니다. 집계 기준 {commit_link(status.source, True)} · {escape(status.source.date)}</p>', "</section>"])
    return lines


def render_schedule_html(status):
    rows, today = status.progress["schedule"], date.fromisoformat(status.source.date[:10])
    if not rows:
        return []
    days = [day(row[key]) for row in rows for key in ("start", "end", "plan_start", "plan_end") if row[key]] + [today]
    first, last = min(days), max(days)
    span = (last - first).days + 1

    def block(kind, start, end, label):
        left, width = 100 * (start - first).days / span, 100 * ((end - start).days + 1) / span
        return f'<i class="{kind}" style="left:{left:.2f}%;width:{width:.2f}%" title="{escape(label)}"></i>'
    lines = ['<section id="schedule" data-tab="schedule">', '<div class="section-head"><h2>일정</h2>'
             f'<span class="muted">기준일 {today.isoformat()}</span></div>',
             f'<p class="headline">{escape(schedule_summary(rows, today))}</p>',
             '<p class="legend"><span><i class="k plan"></i>계획</span><span><i class="k real"></i>실제</span><span><i class="k now"></i>기준일</span></p>',
             '<div class="table-wrap"><table class="plan-table"><thead><tr><th>단계</th><th>담당</th><th>계획</th><th>실제</th><th>상태</th>'
             f'<th class="track-head"><span>{short(first.isoformat())}</span><span>{short(last.isoformat())}</span></th></tr></thead><tbody>']
    group = None
    for number, row in enumerate(rows, 1):
        if schedule_group(row) != group:
            group = schedule_group(row)
            lines.append(f'<tr class="group"><th colspan="6" scope="colgroup">{group}</th></tr>')
        kind, label = schedule_state(row, today)
        track = ""
        if row["plan_end"]:
            track += block("plan", day(row["plan_start"] or row["plan_end"]), day(row["plan_end"]), "계획 " + period(row["plan_start"], row["plan_end"]))
        if row["start"]:
            track += block("real", day(row["start"]), day(row["end"]) or today, "실제 " + period(row["start"], row["end"]))
        planned = escape(plan_text(row))
        if planned == "날짜 미정":
            planned = f'<span class="missing">{planned}</span>'
        lines.append(f'<tr><th scope="row">{number}. {escape(row["name"])}</th><td>{escape(row["owner"])}</td><td>{planned}</td><td>{period(row["start"], row["end"]) or "-"}</td>'
                     f'<td><span class="state {kind}">{label}</span></td><td><div class="track">{track}<i class="now" style="left:{100 * ((today - first).days + 1) / span:.2f}%"></i></div></td></tr>')
    source = status.progress.get("schedule_source")
    origin = f'계획일은 <a href="{escape(source["url"])}">{escape(source["label"])}</a>에 적힌 화면별 일정입니다. ' if source else ""
    origin += escape(status.progress["schedule_note"]) + " " if status.progress.get("schedule_note") else ""
    lines.extend(['</tbody></table></div>', f'<p class="small-note">{origin}실제 날짜는 Git 기록 기준이며, 완료는 화면이 처음 동작한 날입니다. 이후에도 다듬는 작업은 이어집니다. 새 계획일은 <a href="{REPO_URL}/blob/main/doc_for_ai/progress.json">progress.json</a>에 적습니다.</p>', '</section>'])
    return lines


def render_html(status):
    lines = [*render_areas_html(status), *render_schedule_html(status),
             '<section id="screens" data-tab="detail"><div class="section-head"><h2>화면별 진행</h2><span class="muted">파일 기준 자동 집계</span></div>',
             '<div class="table-wrap"><table><thead><tr><th>화면</th><th>기획</th><th>디자인 이미지 → 게임 적용</th><th>게임 화면</th></tr></thead><tbody>']
    for row in status.screens:
        assets = Metric("", row.imported, row.originals, "")
        plan = "✓ 완료" if row.planned else "확인 필요"
        scene = (f'<a href="{REPO_URL}/blob/main/{escape(row.scene_file)}">✓ 있음</a>' if row.scene_file else "없음")
        lines.append(f'<tr><th scope="row">{escape(row.screen.label)}</th><td>{plan}</td><td class="asset"><div class="asset-meter"><i style="width:{assets.percentage or 0:.1f}%"></i></div>{assets.fraction}</td><td>{scene}</td></tr>')
    lines.extend(['</tbody></table></div></section>',
                  '<section id="roles" data-tab="detail"><div class="section-head"><h2>역할별 최근 작업</h2></div>',
                  '<div class="table-wrap"><table><thead><tr><th>역할</th><th>날짜</th><th>작업</th></tr></thead><tbody>'])
    for name, folder, commit in status.roles:
        lines.append(f'<tr><th scope="row">{escape(name)}</th>' + (f'<td>{escape(commit.date[:10])}</td><td>{escape(commit.author)} · {escape(commit.subject)} ({commit_link(commit, True)})</td></tr>' if commit else '<td>-</td><td>기록 없음</td></tr>'))
    lines.append(f'</tbody></table></div><p class="small-note">{escape(NOTE)}</p></section>')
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
