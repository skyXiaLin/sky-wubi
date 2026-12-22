#!/usr/bin/env python3
"""Stage offline dictionaries with public phrases; never access user data. MIT."""
import argparse
from pathlib import Path
import re


def entries(source):
    body = False
    for line in source.splitlines():
        if line.strip() == "...":
            body = True
            continue
        if body and line and not line.startswith("#"):
            fields = line.split("\t")
            if len(fields) >= 2:
                yield fields


def character_codes(source):
    choices = {}
    for row in entries(source):
        word, code = row[:2]
        if len(word) != 1 or not re.fullmatch("[a-y]{1,4}", code):
            continue
        # Original Wubi stems handle simplified/key-name character entries.
        stem = row[3] if len(row) > 3 and row[3] else code
        weight = float(row[2]) if len(row) > 2 else 0
        rank = (len(stem), weight, stem)
        if word not in choices or rank > choices[word][0]:
            choices[word] = (rank, stem)
    return {word: value[1] for word, value in choices.items()}


def phrase_code(word, codes):
    parts = [codes[ch] for ch in word]
    if len(parts) == 2:
        return parts[0][:2] + parts[1][:2]
    if len(parts) == 3:
        return parts[0][0] + parts[1][0] + parts[2][:2]
    return "".join(part[0] for part in [parts[0], parts[1], parts[2], parts[-1]])


def read_phrases(corpus_path):
    seen = set()
    for number, line in enumerate(corpus_path.read_text(encoding="utf-8").splitlines(), 1):
        if not line or line.startswith("#"):
            continue
        fields = line.split("\t")
        if len(fields) != 2:
            raise ValueError(f"{corpus_path}:{number}: expected word and pinyin")
        word, reading = fields
        if word in seen or len(word) < 2 or len(word) > 10:
            raise ValueError(f"{corpus_path}:{number}: duplicate or invalid phrase: {word}")
        if not re.fullmatch(r"[a-z]+(?: [a-z]+)+", reading) or len(reading.split()) != len(word):
            raise ValueError(f"{corpus_path}:{number}: one pinyin syllable per character required")
        seen.add(word)
        yield word, reading


def stage(wubi_path, pinyin_path, corpus_path, output):
    wubi = wubi_path.read_text(encoding="utf-8")
    pinyin = pinyin_path.read_text(encoding="utf-8")
    codes = character_codes(wubi)
    wubi_pairs = {tuple(row[:2]) for row in entries(wubi)}
    pinyin_pairs = {tuple(row[:2]) for row in entries(pinyin)}
    wubi_extra, pinyin_extra, manifest = [], [], []
    for word, reading in read_phrases(corpus_path):
        code = phrase_code(word, codes)  # Missing characters fail the build.
        if not re.fullmatch("[a-y]{4}", code):
            raise ValueError(f"{word}: invalid phrase code: {code}")
        if (word, code) not in wubi_pairs:
            wubi_extra.append(f"{word}\t{code}\t3000000")
        if (word, reading) not in pinyin_pairs:
            pinyin_extra.append(f"{word}\t{reading}\t600")
            pinyin_pairs.add((word, reading))
        manifest.append(f"{word}\t{code}\t{reading}")
    pinyin_manifest = []
    for word, reading in read_phrases(Path(__file__).with_name("pinyin_phrases.tsv")):
        if (word, reading) not in pinyin_pairs:
            pinyin_extra.append(f"{word}\t{reading}\t1200")
            pinyin_pairs.add((word, reading))
        pinyin_manifest.append(f"{word}\t{reading}")
    # Retain the earlier supplemental words as a Rime import. Main dictionary
    # names stay unchanged so existing learning DBs survive an upgrade.
    if "import_tables:" in pinyin.split("...", 1)[0]:
        raise ValueError("expected unmodified base pinyin dictionary")
    pinyin = pinyin.replace("\n...", "\nimport_tables:\n  - sky_pinyin_extra\n...", 1)
    footer = "\n# sky五笔 public phrase supplement (MIT); upstream rows above unchanged.\n"
    output.mkdir(parents=True, exist_ok=True)
    (output / "wubi86.dict.yaml").write_text(wubi.rstrip() + footer + "\n".join(wubi_extra) + "\n", encoding="utf-8")
    (output / "pinyin_simp.dict.yaml").write_text(pinyin.rstrip() + footer + "\n".join(pinyin_extra) + "\n", encoding="utf-8")
    (output / "sky_phrase_codes.tsv").write_text("# word\twubi86\tpinyin\n" + "\n".join(manifest) + "\n", encoding="utf-8")
    (output / "sky_pinyin_phrase_checks.tsv").write_text("# word\tpinyin\n" + "\n".join(pinyin_manifest) + "\n", encoding="utf-8")
    print(f"Public phrases: {len(manifest)}; added Wubi: {len(wubi_extra)}; added Pinyin: {len(pinyin_extra)}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--wubi", type=Path, required=True)
    parser.add_argument("--pinyin", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    stage(args.wubi, args.pinyin, Path(__file__).with_name("modern_phrases.tsv"), args.output)
