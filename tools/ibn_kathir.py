"""Reads content-src/ibn-kathir-en/ for build_content.py.

The English of these passages was translated by AI, so they are kept apart from every
other explanation: they have their own tables, and the app labels them.
"""

import hashlib
import json
import re

GRADES = {"sahih", "hasan"}
PLACE = re.compile(r"\{(\d+):(\d+)(?::(\d+)-(\d+))?\}")
MARK = re.compile(r"\{\d+:\d+\|[^{}|]+\}")
ENDS = tuple('.!?:;"”)]')


def clean(text):
    """A translation without its footnote numbers, as the places were counted."""
    return re.sub(r"\s+", " ", re.sub(r"\[\d+\]", "", text)).strip()


def files(folder):
    return sorted(folder.glob("[01][0-9][0-9].json")) + [
        p for p in (folder / "translation.json", folder / "held-back.txt", folder / "SHA256SUMS") if p.exists()]


def read_held_back(path, quran, errors):
    held = set()
    for line in path.read_text(encoding="utf-8").splitlines() if path.exists() else []:
        if not line.strip() or line.startswith("#"):
            continue
        m = re.match(r"(\d+):(\d+)\s+\S", line)
        key = m and (int(m[1]), int(m[2]))
        if not m or key not in quran:
            errors.append(f"held-back.txt: {line!r} needs an ayah and a reason")
        else:
            held.add(key)
    return held


def join(passages):
    """Joins passages that the source breaks in the middle of a sentence."""
    out = []
    for p in passages:
        if out and not p["omitted"] and not out[-1]["english"].rstrip(" }").endswith(ENDS):
            last = out[-1]
            last["english"] = f'{last["english"].rstrip()} {p["english"].lstrip()}'
            last["arabic"] = f'{last["arabic"].rstrip()} {p["arabic"].lstrip()}'
            last["pages"] = sorted(set(last["pages"]) | set(p["pages"])) if last["volume"] == p["volume"] else last["pages"]
        else:
            out.append(dict(p))
    return out


def read(folder, quran, translations, wanted, errors):
    """Passages and hadith references for the ayahs in `wanted`, or two empty lists without the folder.

    `translations` are the QuranEnc documents of this build. The words of the Qur'an translation
    come from there; the files hold only their places.
    """
    if not folder.exists():
        return [], []
    before = len(errors)
    sums = {}
    for line in (folder / "SHA256SUMS").read_text(encoding="utf-8").splitlines() if (folder / "SHA256SUMS").exists() else []:
        digest, name = line.split(maxsplit=1)
        sums[name] = digest
    for p in sorted(folder.glob("*.json")):
        if hashlib.sha256(p.read_bytes()).hexdigest() != sums.pop(p.name, None):
            errors.append(f"ibn-kathir-en/{p.name}: does not match SHA256SUMS")
    errors += [f"ibn-kathir-en/{name}: missing" for name in sums]
    if len(errors) > before:
        return [], []

    info = json.loads((folder / "translation.json").read_text(encoding="utf-8"))
    source = info.get("key", "english_saheeh")
    doc = next((d for d in translations if d["key"] == source), None)
    if not doc:
        errors.append(f"ibn-kathir-en: needs the translation {source}")
        return [], []
    texts = {(int(a["sura"]), int(a["aya"])): clean(a["translation"]) for a in doc["ayahs"]}
    for n, digest in info["sha256"].items():
        body = "\n".join(texts[k] for k in sorted(texts) if k[0] == int(n))
        if hashlib.sha256(body.encode()).hexdigest() != digest:
            errors.append(f"ibn-kathir-en: surah {n} of {source} is not the text the places were made for")
    held = read_held_back(folder / "held-back.txt", quran, errors)
    if len(errors) > before:
        return [], []

    def words(m):
        key = (int(m[1]), int(m[2]))
        text = texts.get(key, "")
        part = text[int(m[3]):int(m[4])] if m[3] else text
        if not part or (m[3] and int(m[4]) > len(text)):
            raise ValueError(f"no such place {m[0]}")
        return f"{{{m[1]}:{m[2]}|{part}}}"

    passages, hadith = [], []
    for p in sorted(folder.glob("[01][0-9][0-9].json")):
        for r in json.loads(p.read_text(encoding="utf-8"))["ayahs"]:
            key = tuple(int(x) for x in r["ayah"].split(":"))
            if key not in wanted or key in held:
                continue
            where = f"ibn-kathir-en {r['ayah']}"
            rows = []
            for g in r["passages"]:
                try:
                    english = PLACE.sub(words, g["english"])
                except ValueError as e:
                    errors.append(f"{where}: {e}")
                    continue
                if "{" in MARK.sub("", english) or "}" in MARK.sub("", english):
                    errors.append(f"{where}: a mark in the English is broken")
                rows.append({"english": english, "arabic": g["arabic"], "omitted": bool(g.get("left_out_before")),
                             "volume": g["volume"], "pages": g["pages"]})
            for i, g in enumerate(join(rows)):
                pages = f"{g['pages'][0]}" if len(g["pages"]) == 1 else f"{min(g['pages'])}–{max(g['pages'])}"
                passages.append((*key, i, g["english"], g["arabic"], int(g["omitted"]), g["volume"], pages))
            for i, h in enumerate(r.get("hadith", {}).values()):
                graders = list(dict.fromkeys(x["name"] for x in h["graders"]))
                if h["grade"] not in GRADES or not graders or not h.get("number"):
                    errors.append(f"{where}: {h['book']} needs a number, a sahih or hasan grade and a named grader")
                hadith.append((*key, i, h["book"], str(h["number"]), h["grade"], "; ".join(graders)))
    return passages, hadith
