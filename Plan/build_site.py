"""Build screen specifications and publish original image assets. Python 3.10+."""
from __future__ import annotations

import argparse
import html
import json
import re
import shutil
import zipfile
from collections import Counter
from html.parser import HTMLParser
from pathlib import Path

ROOT = Path(__file__).resolve().parent
SOURCE = ROOT / "web-src"
STATUS = {"sample": "샘플", "waiting": "교체 대기", "updated": "최신 반영"}


def esc(value: object) -> str:
    return html.escape(str(value), quote=True)


def read_source(relative: str) -> str:
    path = (SOURCE / relative).resolve()
    if not path.is_relative_to(SOURCE.resolve()):
        raise ValueError(f"Source must stay in web-src: {relative}")
    return path.read_text(encoding="utf-8-sig")


class DocumentCheck(HTMLParser):
    def __init__(self) -> None:
        super().__init__()
        self.ids: list[str] = []
        self.anchors: list[str] = []

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        data = dict(attrs)
        if data.get("id"):
            self.ids.append(data["id"])
        if tag == "a" and data.get("href", "").startswith("#"):
            self.anchors.append(data["href"][1:])
        if (tag == "script" and data.get("src")) or (tag == "link" and data.get("href")):
            raise ValueError("The exported page must work without external CSS or JavaScript")
        if any(name.startswith("on") for name, _ in attrs):
            raise ValueError("Use data attributes and screen.js instead of inline event handlers")


def build() -> str:
    manifest = json.loads(read_source("manifest.json"))
    screens = manifest["screens"]
    if not screens:
        raise ValueError("No screens registered")
    keys = [screen["number"] for screen in screens]
    if len(set(keys)) != len(keys):
        raise ValueError("Duplicate screen number")
    if keys != sorted(keys, key=lambda number: tuple(map(int, number.split("-")))):
        raise ValueError("Screens must be sorted by screen number")
    counts = Counter(screen["status"] for screen in screens)
    css = [read_source("assets/reference.css"), read_source("assets/site.css")]
    scripts = [read_source("assets/site.js")]
    nav = ['<a href="#overview" class="nav-overview">전체 보기</a>']
    rows: list[str] = []
    sections: list[str] = []

    for screen in screens:
        number, title, status = screen["number"], screen["title"], screen["status"]
        if not re.fullmatch(r"\d+(?:-\d+)*", number) or status not in STATUS:
            raise ValueError(f"Invalid screen metadata: {number}")
        content = read_source(screen["content"])
        if re.search(r"<(?:script|style)\b", content, re.I):
            raise ValueError(f"Keep scripts and styles in separate files: {number}")
        if status == "updated":
            if any(not screen.get(key) for key in ("version", "updated", "source")):
                raise ValueError(f"Updated screens require version, updated and source: {number}")
            if "sample" in screen["content"].lower() or "data-sample-content" in content:
                raise ValueError(f"Remove sample content before marking updated: {number}")
        for key, target in (("style", css), ("script", scripts)):
            if screen.get(key):
                if status == "updated" and "sample" in screen[key].lower():
                    raise ValueError(f"Remove sample {key} before marking updated: {number}")
                target.append(read_source(screen[key]))
        anchor = f"screen-{number}"
        label = STATUS[status]
        date = screen.get("updated") or "—"
        version = screen.get("version") or "미반영"
        nav.append(f'<a href="#{anchor}" data-status="{status}">{esc(number)}. {esc(title)}<span>{label}</span></a>')
        rows.append(f'''<tr><th scope="row"><a href="#{anchor}">{esc(number)}. {esc(title)}</a></th>
          <td><span class="screen-status status-{status}">{label}</span></td>
          <td>{esc(version)}</td><td>{esc(date)}</td></tr>''')
        note = {
            "sample": "샘플 · 최신 기획 미반영. 아래 수치·문구·동작은 배포 틀을 확인하기 위한 피드백 예시입니다.",
            "waiting": "교체 대기 · 확정된 화면기획을 받으면 이 자리에 반영합니다.",
            "updated": f"최신 기획 반영 · {version} · {date}",
        }[status]
        sections.append(f'''<section class="sheet screen-sheet" id="{anchor}" data-screen-key="{esc(number)}" data-status="{status}" aria-labelledby="heading-{esc(number)}">
          <div class="sheet-head"><div><div class="sheet-kicker">물류왕 / 화면설계서</div>
            <h2 class="sheet-h1" id="heading-{esc(number)}">{esc(number)}. {esc(title)}</h2>
            <p class="sheet-sub">{esc(screen["summary"])}</p></div>
            <div class="doc-meta"><span class="doc-code">{esc(screen["screen_id"])}</span>
              <span class="screen-status status-{status}">{label}</span>
              <button type="button" class="copy-link" data-copy-screen="{anchor}">화면 링크 복사</button></div></div>
          <div class="screen-notice notice-{status}">{esc(note)}</div>
          {content}
          <footer class="sheet-foot"><span>근거: {esc(screen["source"])}<br>반영 버전: {esc(version)} · 반영일: {esc(date)}</span>
            <a href="#overview">전체 보기 ↑</a></footer>
        </section>''')

    tokens = {
        "TITLE": esc(manifest["title"]),
        "VERSION": esc(manifest["version"]),
        "DATE": esc(manifest["date"]),
        "CSS": "\n".join(css),
        "NAV": "\n".join(nav),
        "ROWS": "\n".join(rows),
        "SCREENS": "\n".join(sections),
        "JS": "\n".join(scripts),
        "UPDATED": str(counts["updated"]),
        "SAMPLE": str(counts["sample"]),
        "WAITING": str(counts["waiting"]),
        "TOTAL": str(len(screens)),
    }
    output = read_source("template.html")
    output = re.sub(r"\{\{([A-Z]+)\}\}", lambda match: tokens[match[1]], output)
    check = DocumentCheck()
    check.feed(output)
    duplicates = [key for key, count in Counter(check.ids).items() if count > 1]
    missing = set(check.anchors) - set(check.ids)
    if duplicates or missing:
        raise ValueError(f"Broken HTML: duplicate IDs={duplicates}, missing anchors={sorted(missing)}")
    if re.search(r"\{\{[A-Z]+\}\}", output):
        raise ValueError("Unresolved template token")
    return output


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Check that the exported page matches its sources")
    parser.add_argument("--output", type=Path, default=ROOT / "index.html")
    args = parser.parse_args()
    output = build()
    for name in ('lobby-4c-board.png', 'lobby-poses-board.png', 'employee-profiles-board.png', 'intro-approved-board.png', 'employee-default-profile.png'):
        source_asset = SOURCE / 'assets' / name
        published_asset = args.output.parent / name
        if args.check:
            if not published_asset.exists() or published_asset.read_bytes() != source_asset.read_bytes():
                raise SystemExit(f'Published image asset is missing or outdated: {name}')
        else:
            args.output.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source_asset, published_asset)
    if args.check:
        if not args.output.exists() or args.output.read_text(encoding="utf-8") != output:
            raise SystemExit("HTML is out of date. Run: python Plan/build_site.py")
        if args.output.resolve() == (ROOT / "index.html").resolve():
            with zipfile.ZipFile(ROOT / "web-src.zip") as archive:
                paths = sorted(path for path in SOURCE.rglob("*") if path.is_file())
                expected = {path.relative_to(ROOT).as_posix(): path.read_bytes() for path in paths}
                actual = {name: archive.read(name) for name in archive.namelist()}
                if actual != expected:
                    raise SystemExit("Source archive is out of date. Run: python Plan/build_site.py")
        print("OK: exported HTML matches sources; screen order, IDs and links validated")
    else:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        temporary = args.output.with_suffix(".html.tmp")
        temporary.write_text(output, encoding="utf-8", newline="\n")
        temporary.replace(args.output)
        if args.output.resolve() == (ROOT / "index.html").resolve():
            archive_path = ROOT / "web-src.zip"
            with zipfile.ZipFile(archive_path.with_suffix(".zip.tmp"), "w", compression=zipfile.ZIP_DEFLATED) as archive:
                for path in sorted(path for path in SOURCE.rglob("*") if path.is_file()):
                    entry = zipfile.ZipInfo(path.relative_to(ROOT).as_posix(), (2026, 12, 11, 0, 0, 0))
                    entry.compress_type = zipfile.ZIP_DEFLATED
                    archive.writestr(entry, path.read_bytes())
            archive_path.with_suffix(".zip.tmp").replace(archive_path)
        print(f"Built: {args.output} ({len(output.encode('utf-8')):,} bytes)")


if __name__ == "__main__":
    main()
