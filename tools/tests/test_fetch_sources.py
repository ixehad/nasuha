"""Tests for tools/fetch_sources.py: retries and the QUL import. Nothing here goes online."""

import hashlib
import http.client
import io
import json
import sys
import tempfile
import unittest
import zipfile
import urllib.error
from email.message import Message
from pathlib import Path

TOOLS = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(TOOLS))

import fetch_sources  # noqa: E402

URL = "https://example.invalid/sura/1"


def http_error(code, retry_after=None):
    headers = Message()
    if retry_after is not None:
        headers["Retry-After"] = retry_after
    return urllib.error.HTTPError(URL, code, "error", headers, None)


class FakeOpener:
    """Raises each error in turn, then returns the body."""

    def __init__(self, *errors, body=b"ok"):
        self.errors = list(errors)
        self.body = body
        self.calls = 0

    def __call__(self, request, timeout):
        self.calls += 1
        if self.errors:
            raise self.errors.pop(0)
        return io.BytesIO(self.body)


class DownloadRetryTests(unittest.TestCase):
    def setUp(self):
        self.waits = []
        self.stderr, sys.stderr = sys.stderr, io.StringIO()

    def tearDown(self):
        sys.stderr = self.stderr

    def download(self, opener):
        return fetch_sources.download(URL, fetch_sources.UA, sleep=self.waits.append, open_url=opener)

    def test_dropped_connection_is_retried(self):
        opener = FakeOpener(urllib.error.URLError(ConnectionResetError(54, "Connection reset by peer")))
        self.assertEqual(self.download(opener), b"ok")
        self.assertEqual(opener.calls, 2)
        self.assertEqual(self.waits, [2.0])

    def test_waits_double_between_attempts(self):
        opener = FakeOpener(ConnectionResetError(), TimeoutError(), http.client.RemoteDisconnected())
        self.assertEqual(self.download(opener), b"ok")
        self.assertEqual(self.waits, [2.0, 4.0, 8.0])

    def test_gives_up_after_the_last_attempt(self):
        opener = FakeOpener(*[ConnectionResetError()] * fetch_sources.ATTEMPTS)
        with self.assertRaises(ConnectionResetError):
            self.download(opener)
        self.assertEqual(opener.calls, fetch_sources.ATTEMPTS)

    def test_busy_server_is_retried_and_its_wait_is_kept(self):
        opener = FakeOpener(http_error(503, retry_after="5"))
        self.assertEqual(self.download(opener), b"ok")
        self.assertEqual(self.waits, [5.0])

    def test_not_found_fails_at_once(self):
        opener = FakeOpener(http_error(404))
        with self.assertRaises(urllib.error.HTTPError):
            self.download(opener)
        self.assertEqual(opener.calls, 1)
        self.assertEqual(self.waits, [])

    def test_other_errors_are_not_retried(self):
        opener = FakeOpener(ValueError("bad"))
        with self.assertRaises(ValueError):
            self.download(opener)
        self.assertEqual(opener.calls, 1)


def qul_zip(folder, raw):
    """A zip shaped like QUL's download, holding `raw` as its JSON file."""
    path = Path(folder) / "qul.zip"
    with zipfile.ZipFile(path, "w") as z:
        z.writestr(fetch_sources.QUL_ENGLISH["member"], json.dumps(raw))
    return path


class QulImportTests(unittest.TestCase):
    def test_group_text_goes_to_each_ayah_and_names_the_group(self):
        raw = {"23:55": {"text": "FIXTURE 23:55-56", "ayah_keys": ["23:55", "23:56"]}, "23:56": "23:55",
               "23:57": {"text": "FIXTURE 23:57"}}
        ayahs = fetch_sources.qul_ayahs(raw)
        self.assertEqual([(a["sura"], a["aya"], a["translation"], a.get("covers")) for a in ayahs],
                         [(23, 55, "FIXTURE 23:55-56", "55–56"), (23, 56, "FIXTURE 23:55-56", "55–56"),
                          (23, 57, "FIXTURE 23:57", None)])

    def test_text_that_explains_only_the_second_ayah_is_kept_for_it_alone(self):
        raw = {"2:3": {"text": "FIXTURE 2:4", "ayah_keys": ["2:3", "2:4"]}, "2:4": "2:3"}
        ayahs = fetch_sources.qul_ayahs(raw)
        self.assertEqual([(a["sura"], a["aya"], a["translation"], a.get("covers")) for a in ayahs],
                         [(2, 4, "FIXTURE 2:4", None)])

    def test_paragraph_markup_is_dropped_and_words_kept(self):
        raw = {"3:3": {"text": "<p>FIXTURE one.</p><p>FIXTURE two.</p>"}, "3:4": {"text": "<p>FIXTURE 3:4</p>"}}
        self.assertEqual([a["translation"] for a in fetch_sources.qul_ayahs(raw)],
                         ["FIXTURE one.\n\nFIXTURE two.", "FIXTURE 3:4"])

    def test_other_markup_is_refused(self):
        with self.assertRaisesRegex(ValueError, "markup"):
            fetch_sources.qul_ayahs({"3:3": {"text": "FIXTURE <b>bold</b>"}})

    def test_group_must_be_a_run_of_ayahs(self):
        with self.assertRaisesRegex(ValueError, "not a run"):
            fetch_sources.qul_ayahs({"1:1": {"text": "FIXTURE", "ayah_keys": ["1:1", "1:3"]}})

    def test_file_with_another_checksum_is_refused(self):
        with tempfile.TemporaryDirectory() as d, self.assertRaises(SystemExit) as cm:
            fetch_sources.import_qul(qul_zip(d, {"1:1": {"text": "FIXTURE 1:1"}}), out_dir=d)
        self.assertIn("checksum", str(cm.exception))

    def test_import_writes_a_tafsir_file(self):
        with tempfile.TemporaryDirectory() as d:
            path = qul_zip(d, {"1:1": {"text": "FIXTURE 1:1"}})
            stdout, sys.stdout = sys.stdout, io.StringIO()
            try:
                fetch_sources.import_qul(path, out_dir=d, expected_md5=hashlib.md5(path.read_bytes()).hexdigest())
            finally:
                sys.stdout = stdout
            doc = json.loads((Path(d) / fetch_sources.QUL_ENGLISH["out"]).read_text(encoding="utf-8"))
        self.assertEqual((doc["kind"], doc["book"], doc["language"], doc["version"]),
                         ("tafsir", "Al-Mukhtasar fi Tafsir al-Qur'an", "en", fetch_sources.QUL_ENGLISH["version"]))
        self.assertEqual(doc["ayahs"], [{"sura": 1, "aya": 1, "translation": "FIXTURE 1:1", "footnotes": ""}])


if __name__ == "__main__":
    unittest.main()
