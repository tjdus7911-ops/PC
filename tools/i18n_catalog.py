"""Build game/i18n/catalog.json from tools/i18n/translations.tsv (ko<TAB>en<TAB>ja, \\n escaped).

Run tools/i18n_extract.py first; this reports any source string without a translation and any
translation whose {n} placeholders differ from the Korean source.
"""
import json, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TSV = os.path.join(ROOT, "tools", "i18n", "translations.tsv")
SRC = os.path.join(ROOT, "game", "i18n", "source_strings.json")
OUT = os.path.join(ROOT, "game", "i18n", "catalog.json")
PH = re.compile(r"\{\d+\}")


def unesc(s):
    return s.replace("\\n", "\n")


def load():
    rows = {}
    for line in open(TSV, encoding="utf-8").read().split("\n"):
        if not line or line.startswith("#"):
            continue
        ko, en, ja = line.split("\t")
        rows[unesc(ko)] = {"en": unesc(en), "ja": unesc(ja)}
    return rows


def main():
    rows = load()
    src = json.load(open(SRC, encoding="utf-8"))
    bad = 0
    for k, v in rows.items():
        for l in ("en", "ja"):
            if sorted(PH.findall(k)) != sorted(PH.findall(v[l])):
                print("placeholder mismatch [%s]: %r -> %r" % (l, k, v[l])); bad += 1
    missing = [s for s in src if s not in rows]
    for m in missing:
        print("missing:", json.dumps(m, ensure_ascii=False))
    cat = {k: rows[k] for k in sorted(rows) if k in src}
    json.dump(cat, open(OUT, "w", encoding="utf-8"), ensure_ascii=False, indent=1, sort_keys=True)
    print("%d entries · %d missing · %d unused · %d bad" % (len(cat), len(missing), len(rows) - len(cat), bad))
    return 1 if (missing or bad) else 0


if __name__ == "__main__":
    sys.exit(main())
