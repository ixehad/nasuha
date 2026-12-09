#!/usr/bin/env python3
"""Build the privacy and terms web page from PRIVACY.md.

    python3 tools/build_privacy_page.py          # write docs/privacy/index.html
    python3 tools/build_privacy_page.py --check  # exit 1 if the page is out of date

PRIVACY.md is the one source of the text. The page is served by GitHub Pages
from the docs folder, and its address is the privacy URL in App Store Connect.
"""

import argparse
import html
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCE = ROOT / "PRIVACY.md"
PAGE = ROOT / "docs" / "privacy" / "index.html"
REPOSITORY = "https://github.com/ixehad/nasuha"

LOGO = (
    '<svg viewBox="0 0 512 512" aria-hidden="true"><rect width="512" height="512" rx="114" fill="#5B3FA8"/>'
    '<path d="M118 196C96 300 148 410 249 414L249 356C186 350 150 290 160 206C162 186 124 178 118 196Z" fill="#FFF"/>'
    '<path d="M394 196C416 300 364 410 263 414L263 356C326 350 362 290 352 206C350 186 388 178 394 196Z" fill="#FFF"/>'
    '<path d="M256 120L294 158L256 196L218 158Z" fill="#F2A65A"/></svg>'
)

STYLE = """
:root { --bg:#FFFFFF; --fill:#F6F5FA; --line:#ECEAF3; --ink:#16141F; --ink2:#3B3850; --muted:#605D70; --accent:#5B3FA8; }
@media (prefers-color-scheme: dark) {
  :root { --bg:#000000; --fill:#1C1C21; --line:#2A2A31; --ink:#F5F4F8; --ink2:#D6D4DE; --muted:#A4A2B0; --accent:#B7A1F4; }
}
* { box-sizing: border-box; }
body { margin: 0; background: var(--bg); color: var(--ink2);
  font: 17px/1.6 -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif; }
main { max-width: 680px; margin: 0 auto; padding: 40px 20px 64px; }
header { display: flex; align-items: center; gap: 14px; margin-bottom: 28px; }
header svg { width: 52px; height: 52px; flex: none; }
h1 { margin: 0; font-size: 28px; line-height: 1.2; color: var(--ink); }
.updated { margin: 2px 0 0; color: var(--muted); font-size: 15px; }
h2 { margin: 40px 0 6px; padding-top: 24px; border-top: 1px solid var(--line); font-size: 22px; color: var(--ink); }
.summary { margin: 0 0 18px; padding: 14px 16px; background: var(--fill); border-radius: 14px; color: var(--ink); font-weight: 600; }
p { margin: 0 0 14px; }
strong { color: var(--ink); }
a { color: var(--accent); }
footer { margin-top: 40px; color: var(--muted); font-size: 15px; }
"""


def inline(text):
    """Escape a line and turn **bold** and [label](link) into HTML."""
    text = html.escape(text, quote=False)
    text = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", text)

    def link(match):
        label, target = match.group(1), match.group(2)
        if not re.match(r"https?://", target):
            target = f"{REPOSITORY}/blob/main/{target}"
        return f'<a href="{html.escape(target)}">{label}</a>'

    text = re.sub(r"\[([^\]]+)\]\(([^)]+)\)", link, text)
    return re.sub(r"(?<![\"=>])(https?://[^\s<]+[^\s<.,])", r'<a href="\1">\1</a>', text)


def render(markdown):
    lines = [line.rstrip() for line in markdown.splitlines()]
    title = lines[0].removeprefix("# ").strip()
    updated = ""
    body = []
    for line in lines[1:]:
        if not line:
            continue
        if line.startswith("Last updated"):
            updated = line.split(".")[0]
        elif line.startswith("## "):
            body.append(f"<h2>{inline(line[3:])}</h2>")
        elif line.startswith("In short:"):
            body.append(f'<p class="summary">{inline(line)}</p>')
        else:
            body.append(f"<p>{inline(line)}</p>")
    content = "\n".join(body)
    return f"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{html.escape(title)}</title>
<meta name="description" content="How the Nasuha app handles your data: nothing about you leaves your phone.">
<style>{STYLE}</style>
</head>
<body>
<main>
<header>{LOGO}<div><h1>{html.escape(title)}</h1><p class="updated">{html.escape(updated)}</p></div></header>
{content}
<footer>This page is built from <a href="{REPOSITORY}/blob/main/PRIVACY.md">PRIVACY.md</a> and matches the Privacy and terms screen in the app.</footer>
</main>
</body>
</html>
"""


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="fail if the page is out of date")
    args = parser.parse_args(argv)
    page = render(SOURCE.read_text(encoding="utf-8"))
    if args.check:
        if not PAGE.exists() or PAGE.read_text(encoding="utf-8") != page:
            print(f"{PAGE.relative_to(ROOT)} is out of date: run python3 tools/build_privacy_page.py", file=sys.stderr)
            return 1
        return 0
    PAGE.parent.mkdir(parents=True, exist_ok=True)
    PAGE.write_text(page, encoding="utf-8")
    print(f"wrote {PAGE.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
