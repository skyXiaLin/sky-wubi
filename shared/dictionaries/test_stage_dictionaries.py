#!/usr/bin/env python3
"""Regression checks against the checked-in upstream Wubi table. MIT."""
from pathlib import Path
import tempfile
import unittest

from stage_dictionaries import character_codes, entries, phrase_code, stage

ROOT = Path(__file__).parent
WUBI = ROOT / "wubi86.dict.yaml"
PINYIN = ROOT / "pinyin_simp.dict.yaml"
CORPUS = ROOT / "modern_phrases.tsv"


class PhraseTests(unittest.TestCase):
    def test_known_wubi86_codes(self):
        codes = character_codes(WUBI.read_text())
        for word, expected in {"你好": "wqvb", "人工智能": "watc", "大模型": "dsga",
                               "短视频": "tphi", "直播带货": "frgw", "与此同时": "ghmj",
                               "情绪价值": "nxww", "松弛感": "sxdg", "计算机": "ytsm"}.items():
            self.assertEqual(phrase_code(word, codes), expected, word)

    def test_upstream_and_existing_frequencies_preserved(self):
        wubi_bytes, pinyin_bytes = WUBI.read_bytes(), PINYIN.read_bytes()
        with tempfile.TemporaryDirectory() as tmp:
            output = Path(tmp)
            stage(WUBI, PINYIN, CORPUS, output)
            for base in [WUBI, PINYIN]:
                original = list(entries(base.read_text()))
                staged = list(entries((output / base.name).read_text()))
                self.assertEqual(staged[:len(original)], original)
                pairs = [tuple(row[:2]) for row in staged]
                # There may be preexisting duplicates; no new duplicates.
                self.assertEqual(len(pairs)-len(set(pairs)), len(original)-len({tuple(r[:2]) for r in original}))
            manifest = (output / "sky_phrase_codes.tsv").read_bytes()
            stage(WUBI, PINYIN, CORPUS, output)
            self.assertEqual((output / "sky_phrase_codes.tsv").read_bytes(), manifest)
        self.assertEqual(WUBI.read_bytes(), wubi_bytes)
        self.assertEqual(PINYIN.read_bytes(), pinyin_bytes)

    def test_reject_invalid_corpus(self):
        for text in ["人工智能\tren gong zhi\n", "人工智能\tren gong zhi neng\n人工智能\tren gong zhi neng\n",
                     "不存在的字🙂\tbu cun zai de zi a\n", "词\tci\n", "大模型\tda mo xing\textra\n"]:
            with self.subTest(text=text), tempfile.TemporaryDirectory() as tmp:
                corpus = Path(tmp) / "bad.tsv"
                corpus.write_text(text)
                with self.assertRaises((ValueError, KeyError)):
                    stage(WUBI, PINYIN, corpus, Path(tmp)/"out")


if __name__ == "__main__":
    unittest.main()
