#!/usr/bin/env python3
"""Check the downloaded sources against tools/sources.lock.json.

    python3 tools/check_sources.py           # fails if any source text changed
    python3 tools/check_sources.py --write   # record the current sources

The cloud build downloads the sources fresh each time. This check stops it if
Tanzil, QuranEnc or QUL has changed a text, so the app never changes without review.
For QuranEnc and QUL files it compares the version and the ayah texts (not the
fetch date); for Tanzil files it compares the whole file.
"""

import argparse
import hashlib
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "content-src"
LOCK = ROOT / "tools" / "sources.lock.json"


def fingerprint(path):
    """What must not change in a source file."""
    if path.suffix == ".json":
        doc = json.loads(path.read_text(encoding="utf-8"))
        body = json.dumps(doc["ayahs"], ensure_ascii=False, sort_keys=True).encode("utf-8")
        return {"version": doc["version"], "ayahs": len(doc["ayahs"]),
                "sha256": hashlib.sha256(body).hexdigest()}
    return {"sha256": hashlib.sha256(path.read_bytes()).hexdigest()}


def current():
    files = (sorted(SRC.glob("tanzil/*.xml")) + sorted(SRC.glob("quranenc/*.json"))
             + sorted(SRC.glob("qul/*.json")))
    return {str(p.relative_to(SRC)): fingerprint(p) for p in files}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--write", action="store_true", help="record the current sources in the lock file")
    args = ap.parse_args()
    now = current()
    if args.write:
        LOCK.write_text(json.dumps(now, indent=1, sort_keys=True) + "\n", encoding="utf-8")
        print(f"Recorded {len(now)} source files in {LOCK.relative_to(ROOT)}")
        return
    locked = json.loads(LOCK.read_text(encoding="utf-8"))
    problems = [f"missing: {k}" for k in locked if k not in now]
    problems += [f"not in the lock file: {k}" for k in now if k not in locked]
    problems += [f"changed: {k} (locked {locked[k]}, now {now[k]})"
                 for k in locked if k in now and locked[k] != now[k]]
    if problems:
        sys.exit("Sources differ from tools/sources.lock.json:\n  " + "\n  ".join(problems)
                 + "\nReview the change, then run: python3 tools/check_sources.py --write")
    print(f"All {len(now)} source files match the lock file")


if __name__ == "__main__":
    main()
