"""Tests for tools/check_sources.py."""

import json
import sys
import tempfile
import unittest
from pathlib import Path

TOOLS = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(TOOLS))

import check_sources  # noqa: E402


def write(path, last_update, text):
    doc = {"key": "k", "version": "1.0.0", "last_update": last_update,
           "ayahs": [{"sura": 1, "aya": 1, "translation": text, "footnotes": ""}]}
    path.write_text(json.dumps(doc), encoding="utf-8")
    return check_sources.fingerprint(path)


class CheckSourcesTests(unittest.TestCase):
    def test_fetch_date_is_ignored(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / "k.json"
            self.assertEqual(write(p, "01/01/2026", "text"), write(p, "17/12/2026", "text"))

    def test_text_change_is_caught(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / "k.json"
            self.assertNotEqual(write(p, "01/01/2026", "text"), write(p, "01/01/2026", "text."))

    def test_lock_file_lists_every_source(self):
        locked = json.loads(check_sources.LOCK.read_text(encoding="utf-8"))
        self.assertIn("tanzil/quran-uthmani.xml", locked)
        self.assertIn("quranenc/english_saheeh.json", locked)
        self.assertIn("quranenc/bengali_zakaria.json", locked)
        self.assertIn("qul/english_mokhtasar.json", locked)


if __name__ == "__main__":
    unittest.main()
