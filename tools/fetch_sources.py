#!/usr/bin/env python3
"""Download the approved sources into content-src/. Nothing here edits text.

    python3 tools/fetch_sources.py --agree-tanzil-terms     # Tanzil text + metadata
    python3 tools/fetch_sources.py --quranenc               # QuranEnc translations
    python3 tools/fetch_sources.py --quranenc --mukhtasar   # + Al-Mukhtasar tafsir
    python3 tools/fetch_sources.py --qul-zip FILE           # English Al-Mukhtasar from QUL

Tanzil: Arabic text only (never its translations). Its terms (CC BY 3.0, text
unchanged, credit kept) must be accepted by the maintainer, hence the flag.
QuranEnc: the ayah's Arabic in QuranEnc responses is dropped; Arabic comes from Tanzil.
QUL: its downloads need a free account, so the file is downloaded by hand and
imported here. It must match the checksum QUL publishes for it.
"""

import argparse
import hashlib
import http.client
import io
import json
import re
import socket
import sys
import time
import urllib.error
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "content-src"
UA = {"User-Agent": "content-fetch/1.0"}

TANZIL_TEXT = ("https://tanzil.net/pub/download/index.php?"
               "marks=true&sajdah=true&tatweel=true&quranType=uthmani&outType=xml&agree=true")
# No "rub" option: Tanzil then leaves out the rub el hizb sign, which marks a page division, not part of an ayah.
TANZIL_META = "https://tanzil.net/res/text/metadata/quran-data.xml"
QURANENC_LIST = "https://quranenc.com/api/v1/translations/list"
QURANENC_INDEX = "https://quranenc.com/en/home"
QURANENC_SURA = "https://quranenc.com/api/v1/translation/sura/{key}/{sura}"

TRANSLATIONS = {"english_saheeh": "en", "bengali_zakaria": "bn"}
# QuranEnc withdrew its unversioned English Al-Mukhtasar in December 2026, so the English
# comes from QUL (see QUL_ENGLISH). Add "english_mokhtasar": "en" back once QuranEnc publishes
# a versioned English release; the build then uses QuranEnc's text instead of QUL's.
MUKHTASAR = {"arabic_mokhtasar": "ar", "bengali_mokhtasar": "bn"}

# English Al-Mukhtasar from QUL, Tarteel's Quranic Universal Library. Download the JSON file
# from the page below while signed in, then import it with --qul-zip.
QUL_ENGLISH = {
    "key": "english-al-mukhtasar",
    "language": "en",
    "title": "English Al-Mukhtasar",
    "version": "1750675955",
    "last_update": "23/06/2025",
    "source_url": "https://qul.tarteel.ai/resources/tafsir/english-al-mukhtasar",
    "md5": "f08298c53976f6e948d188bf62b71cb3",
    "member": "abridged-explanation-of-the-quran.json",
    "out": "english_mokhtasar.json",
}
# In these groups of two ayahs QUL's text explains only the second ayah: the part for the
# first is missing, as a comparison with the Arabic Al-Mukhtasar shows (the first five are QUL
# issue 968). The text is kept for the second ayah, and the first is left without an English
# explanation.
QUL_SECOND_AYAH_ONLY = {(2, 3), (4, 98), (14, 49), (37, 165), (42, 49), (11, 54)}


# A dropped connection or a busy server is retried a few times, waiting longer each time.
# Anything else, such as "not found", fails at once, so a real problem is never hidden.
ATTEMPTS = 4
FIRST_WAIT = 2.0
RETRY_STATUS = {429, 500, 502, 503, 504}


def is_transient(error):
    """True for errors that a later attempt can get past: a busy server or a dropped connection."""
    if isinstance(error, urllib.error.HTTPError):
        return error.code in RETRY_STATUS
    # socket.timeout is not yet TimeoutError on Python 3.9, which Xcode Cloud runs.
    return isinstance(error, (urllib.error.URLError, ConnectionError, TimeoutError, socket.timeout,
                              http.client.HTTPException))


def wait_before_retry(error, attempt):
    """Seconds to wait before the next attempt: the server's Retry-After if it gives a short one, else doubling."""
    if isinstance(error, urllib.error.HTTPError):
        after = (error.headers or {}).get("Retry-After", "")
        if after.isdigit() and int(after) <= 60:
            return float(after)
    return FIRST_WAIT * 2 ** (attempt - 1)


def download(url, headers, sleep=time.sleep, open_url=urllib.request.urlopen):
    """The body of `url`, retrying a busy server or a dropped connection up to ATTEMPTS times."""
    for attempt in range(1, ATTEMPTS + 1):
        try:
            with open_url(urllib.request.Request(url, headers=headers), timeout=60) as r:
                return r.read()
        except Exception as error:  # noqa: BLE001 - sorted by is_transient below
            if attempt == ATTEMPTS or not is_transient(error):
                raise
            seconds = wait_before_retry(error, attempt)
            print(f"{url}: {error}; trying again in {seconds:g} s ({attempt} of {ATTEMPTS - 1} retries)",
                  file=sys.stderr)
            sleep(seconds)


def get(url):
    return download(url, UA)


def fetch_tanzil():
    out = SRC / "tanzil"
    out.mkdir(parents=True, exist_ok=True)
    (out / "quran-uthmani.xml").write_bytes(get(TANZIL_TEXT))
    (out / "quran-data.xml").write_bytes(get(TANZIL_META))
    print("Tanzil text and metadata saved to", out)


def page_text(url):
    """A web page as plain text."""
    html = download(url, {"User-Agent": "Mozilla/5.0"}).decode("utf-8", "replace")
    title = re.search(r"<title>(.*?)</title>", html, re.S)
    body = re.sub(r"<script.*?</script>|<style.*?</style>", "", html, flags=re.S)
    body = re.sub(r"\s+", " ", re.sub(r"<[^>]+>", " ", body))
    return (title.group(1).strip() if title else ""), body


def site_info(key):
    """Title, version and date of a translation that the API serves but leaves out of its list.

    They are read from QuranEnc's own pages: the title from the translation's page, and the
    version and date from the same page ("Version V1.1.1 Last update 22/05/2021"), or else
    from the index, where each entry reads "22/05/2021 - V1.1.1 <title>".
    """
    try:
        title, page = page_text(f"https://quranenc.com/en/browse/{key}")
    except urllib.error.HTTPError:
        return None
    title = title.replace(" - Encyclopedia of the Noble Quran", "").strip()
    if not title:
        return None
    found = re.search(r"Version V(\d+(?:\.\d+)+) Last update (\d\d/\d\d/\d{4})", page)
    if found:
        return {"title": title, "version": found.group(1), "last_update": found.group(2)}
    _, index = page_text(QURANENC_INDEX)
    found = re.search(r"(\d\d/\d\d/\d{4}) - V(\d+(?:\.\d+)+) " + re.escape(title), index)
    if not found:
        return None
    return {"title": title, "version": found.group(2), "last_update": found.group(1)}


def fetch_quranenc(keys, kind):
    catalogue = {t["key"]: t for t in json.loads(get(QURANENC_LIST))["translations"]}
    out = SRC / "quranenc"
    out.mkdir(parents=True, exist_ok=True)
    for key, lang in keys.items():
        info = catalogue.get(key) or site_info(key)
        if not info:
            if kind == "tafsir":
                # Not published on QuranEnc in this language: leave it out.
                print(f"{key}: not published on QuranEnc, skipped")
                continue
            sys.exit(f"QuranEnc has no translation {key!r}, or its version could not be read")
        ayahs = []
        for sura in range(1, 115):
            for a in json.loads(get(QURANENC_SURA.format(key=key, sura=sura)))["result"]:
                ayahs.append({"sura": int(a["sura"]), "aya": int(a["aya"]),
                              "translation": a["translation"], "footnotes": a.get("footnotes") or ""})
            time.sleep(0.2)
        doc = {"key": key, "language": lang, "title": info.get("title", key), "version": str(info["version"]),
               "last_update": str(info.get("last_update", "")), "kind": kind,
               "source_url": f"https://quranenc.com/en/browse/{key}", "ayahs": ayahs}
        if kind == "tafsir":
            doc["book"] = "Al-Mukhtasar fi Tafsir al-Qur'an"
        (out / f"{key}.json").write_text(json.dumps(doc, ensure_ascii=False, indent=1), encoding="utf-8")
        print(f"{key} v{doc['version']}: {len(ayahs)} ayahs")


def qul_paragraphs(text, where):
    """QUL wraps a few texts in HTML paragraphs. The words are kept, with a blank line between paragraphs."""
    text = re.sub(r"\s*</p>\s*<p>\s*", "\n\n", text.strip())
    text = re.sub(r"^<p>\s*|\s*</p>$", "", text)
    if re.search(r"<[a-zA-Z/!][^>]*>", text):
        raise ValueError(f"{where}: markup other than paragraphs in the text")
    return text


def qul_ayahs(raw):
    """One entry per ayah from QUL's tafsir JSON, in the same shape as QuranEnc's.

    QUL gives the first ayah of a group {"text": ..., "ayah_keys": [...]}, and each other ayah of
    the group the key of that first ayah. Every ayah of a group gets the group's text, and
    "covers" names the ayahs the text explains together, such as "54–55".
    """
    def parse(key):
        sura, aya = key.split(":")
        return int(sura), int(aya)

    ayahs = []
    for key, value in raw.items():
        here = parse(key)
        first = parse(value) if isinstance(value, str) else here
        head = raw.get(value) if isinstance(value, str) else value
        if not isinstance(head, dict) or not str(head.get("text", "")).strip():
            raise ValueError(f"{key}: no text")
        group = [parse(k) for k in head.get("ayah_keys", [f"{first[0]}:{first[1]}"])]
        numbers = [a for _, a in group]
        if (here not in group or len({s for s, _ in group}) != 1
                or numbers != list(range(numbers[0], numbers[0] + len(numbers)))):
            raise ValueError(f"{key}: group {head.get('ayah_keys')} is not a run of ayahs that includes it")
        if first in QUL_SECOND_AYAH_ONLY:
            if len(group) != 2:
                raise ValueError(f"{key}: expected a group of two ayahs, got {head.get('ayah_keys')}")
            if here == first:
                continue
            group = [here]
        entry = {"sura": here[0], "aya": here[1], "translation": qul_paragraphs(head["text"], key),
                 "footnotes": ""}
        if len(group) > 1:
            entry["covers"] = f"{numbers[0]}–{numbers[-1]}"
        ayahs.append(entry)
    return sorted(ayahs, key=lambda a: (a["sura"], a["aya"]))


def import_qul(zip_path, out_dir=None, expected_md5=None):
    """Convert QUL's English Al-Mukhtasar download into content-src/qul/."""
    info = QUL_ENGLISH
    want = expected_md5 or info["md5"]
    data = Path(zip_path).read_bytes()
    md5 = hashlib.md5(data).hexdigest()
    if md5 != want:
        sys.exit(f"{zip_path}: checksum {md5} does not match the one QUL publishes ({want}). "
                 f"Download it again from {info['source_url']}")
    with zipfile.ZipFile(io.BytesIO(data)) as z:
        raw = json.loads(z.read(info["member"]).decode("utf-8"))
    try:
        ayahs = qul_ayahs(raw)
    except ValueError as error:
        sys.exit(f"{zip_path}: {error}")
    doc = {"key": info["key"], "language": info["language"], "title": info["title"],
           "version": info["version"], "last_update": info["last_update"], "kind": "tafsir",
           "book": "Al-Mukhtasar fi Tafsir al-Qur'an", "source_url": info["source_url"], "ayahs": ayahs}
    out = Path(out_dir) if out_dir else SRC / "qul"
    out.mkdir(parents=True, exist_ok=True)
    (out / info["out"]).write_text(json.dumps(doc, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"{info['key']} v{info['version']}: {len(ayahs)} ayahs")
    return doc


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--agree-tanzil-terms", action="store_true")
    ap.add_argument("--quranenc", action="store_true")
    ap.add_argument("--mukhtasar", action="store_true")
    ap.add_argument("--qul-zip", metavar="FILE", help="import the English Al-Mukhtasar downloaded from QUL")
    a = ap.parse_args()
    if not (a.agree_tanzil_terms or a.quranenc or a.qul_zip):
        ap.print_help()
        return
    if a.agree_tanzil_terms:
        fetch_tanzil()
    if a.quranenc:
        fetch_quranenc(TRANSLATIONS, "translation")
        if a.mukhtasar:
            fetch_quranenc(MUKHTASAR, "tafsir")
    if a.qul_zip:
        import_qul(a.qul_zip)


if __name__ == "__main__":
    main()
