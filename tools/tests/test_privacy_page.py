"""Tests for tools/build_privacy_page.py."""

import sys
import unittest
from pathlib import Path

TOOLS = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(TOOLS))

import build_privacy_page  # noqa: E402


class PrivacyPageTests(unittest.TestCase):
    def test_page_matches_privacy_md(self):
        self.assertEqual(build_privacy_page.main(["--check"]), 0)

    def test_every_paragraph_is_on_the_page(self):
        page = build_privacy_page.render(build_privacy_page.SOURCE.read_text(encoding="utf-8"))
        for heading in ("No account, no tracking", "Recitation", "Not a fatwa", "No warranty"):
            self.assertIn(f"<strong>{heading}.</strong>", page)

    def test_links(self):
        html = build_privacy_page.inline("See [CREDITS.md](CREDITS.md) or https://example.org/x.")
        self.assertIn('href="https://github.com/ixehad/nasuha/blob/main/CREDITS.md"', html)
        self.assertIn('<a href="https://example.org/x">https://example.org/x</a>.', html)

    def test_text_is_escaped(self):
        self.assertEqual(build_privacy_page.inline("a < b & c"), "a &lt; b &amp; c")


if __name__ == "__main__":
    unittest.main()
