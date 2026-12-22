#!/usr/bin/env python3
"""Stage the public documentation site without invoking Jekyll."""
from html import escape
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import quote, unquote, urlsplit
import re
import shutil
import sys

ROOT = Path(__file__).resolve().parents[2]
GITHUB_DOCS = "https://github.com/codyssey-prj-games/game_logis/blob/main/"
HTML_FILES = (
    Path("dashboard.html"),
    Path("api/docs/overview.html"),
    Path("Plan/index.html"),
    Path("Plan/demo/index.html"),
)
MARKDOWN_LINK = re.compile(r'(?P<prefix>\bhref\s*=\s*)(?P<quote>["\'])(?P<url>[^"\']+)(?P=quote)', re.I)


def rewrite_markdown_links(source, text):
    """Keep local source links usable; publish GitHub's rendered Markdown links."""
    def rewrite(match):
        url = urlsplit(match["url"])
        if url.scheme or url.netloc or not url.path.lower().endswith(".md"):
            return match[0]
        target = (ROOT / source.parent / unquote(url.path)).resolve()
        relative = target.relative_to(ROOT)
        if not target.is_file():
            raise FileNotFoundError(f"{source}: {relative}")
        published = GITHUB_DOCS + quote(relative.as_posix(), safe="/")
        if url.query:
            published += "?" + url.query
        if url.fragment:
            published += "#" + url.fragment
        return match["prefix"] + match["quote"] + escape(published, quote=True) + match["quote"]
    return MARKDOWN_LINK.sub(rewrite, text)


class LinkChecker(HTMLParser):
    """Check literal relative hyperlinks and assets against the staged site."""
    def __init__(self, output, source):
        super().__init__()
        self.output = output
        self.source = source

    def handle_starttag(self, tag, attrs):
        for name, value in attrs:
            if name not in ("href", "src") or not value or value.startswith(("data:", "${")):
                continue
            url = urlsplit(value)
            if url.scheme or url.netloc or not url.path:
                continue
            target = (self.output / self.source.parent / unquote(url.path)).resolve()
            target.relative_to(self.output)
            if target.is_dir():
                target = target / "index.html"
            if not target.is_file():
                raise FileNotFoundError(f"{self.source}: missing public link {value}")


def main():
    if len(sys.argv) != 2:
        raise SystemExit("Usage: python3 .github/scripts/build_pages.py OUTPUT_DIRECTORY")
    output = Path(sys.argv[1]).resolve()
    output.mkdir(parents=True, exist_ok=False)

    for path in HTML_FILES:
        target = output / path
        target.parent.mkdir(parents=True, exist_ok=True)
        if path in (Path("dashboard.html"), Path("api/docs/overview.html")):
            target.write_text(rewrite_markdown_links(path, (ROOT / path).read_text(encoding="utf-8")),
                              encoding="utf-8")
        else:
            shutil.copy2(ROOT / path, target)

    # The existing Plan sharing guide also lists the preview images as public.
    pdfs = sorted((ROOT / "Plan").glob("*.pdf"))
    if not pdfs:
        raise FileNotFoundError("Plan PDF")
    assets = sorted((ROOT / "Plan/assets/images").rglob("*.png"))
    for source in [*pdfs, *assets]:
        target = output / source.relative_to(ROOT)
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source, target)

    shutil.copy2(ROOT / ".nojekyll", output / ".nojekyll")
    (output / "index.html").write_text(
        '<!doctype html><html lang="ko"><meta charset="utf-8">'
        '<meta http-equiv="refresh" content="0; url=dashboard.html">'
        '<title>물류왕 프로젝트 현황</title>'
        '<a href="dashboard.html">물류왕 프로젝트 현황 열기</a></html>\n',
        encoding="utf-8",
    )

    for path in (*HTML_FILES, Path("index.html")):
        LinkChecker(output, path).feed((output / path).read_text(encoding="utf-8"))

    files = [path for path in output.rglob("*") if path.is_file()]
    size = sum(path.stat().st_size for path in files)
    print(f"Static site: {len(files)} files, {size / 1024**2:.2f} MiB")
    for path in sorted(files):
        print(path.relative_to(output))


if __name__ == "__main__":
    main()
