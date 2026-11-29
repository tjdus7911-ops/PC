"""Japanese UI font subsets (fallback behind the Korean Noto Sans KR subsets).

Glyphs: ASCII, kana, CJK punctuation, full-width forms, and every character used in the
Japanese column of tools/i18n/translations.tsv. Rerun after adding translations.
"""
import os, sys
from fontTools.ttLib import TTCollection
from fontTools import subset

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "assets", "fonts")
SRC = {"Regular": "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",
       "Bold": "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"}


def chars():
    cs = set(chr(c) for c in range(0x20, 0x7F))
    cs |= set(chr(c) for c in range(0x3000, 0x30FF + 1))    # CJK punct, hiragana, katakana
    cs |= set(chr(c) for c in range(0xFF01, 0xFF5F))        # full-width forms
    cs |= set("…—–·「」『』（）！？：；、。〜ー●○▼▲★☆×")
    for line in open(os.path.join(ROOT, "tools", "i18n", "translations.tsv"), encoding="utf-8"):
        parts = line.rstrip("\n").split("\t")
        if len(parts) == 3:
            cs |= set(parts[2])
    return "".join(sorted(cs))


def main():
    text = chars()
    for w, path in SRC.items():
        coll = TTCollection(path)
        font = next(f for f in coll.fonts if "JP" in f["name"].getDebugName(1))
        opts = subset.Options()
        opts.layout_features = ["*"]
        opts.name_IDs = ["*"]
        opts.notdef_outline = True
        sub = subset.Subsetter(opts)
        sub.populate(text=text)
        sub.subset(font)
        dst = os.path.join(OUT, "NotoSansJP-%s-subset.otf" % w)
        font.save(dst)
        print(dst, os.path.getsize(dst) // 1024, "KB", len(text), "chars")


if __name__ == "__main__":
    sys.exit(main())
