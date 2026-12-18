"""Tests for the retries in tools/fetch_sources.py. Nothing here goes online."""

import http.client
import io
import sys
import unittest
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


if __name__ == "__main__":
    unittest.main()
