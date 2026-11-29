"""Collect every player-facing Korean string from the GDScript sources.

Format specifiers (%d, %02d, %s, %.1f …) become {0}, {1} … so a template matches any value.
Output: game/i18n/source_strings.json  (sorted list)
Run: python3 tools/i18n_extract.py
"""
import json, os, re, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC = os.path.join(ROOT, "game", "scripts")
HANGUL = re.compile(r"[가-힣ㄱ-ㆎ]")
LIT = re.compile(r'"""(.*?)"""|"((?:[^"\\\n]|\\.)*)"', re.S)
FMT = re.compile(r"%(?:\d*\.?\d*)[dsf]")


def templ(s):
    n = [0]
    def rep(m):
        r = "{%d}" % n[0]
        n[0] += 1
        return r
    return FMT.sub(rep, s)


def strings():
    out = set()
    for d, _, files in os.walk(SRC):
        for f in files:
            if not f.endswith(".gd"):
                continue
            code = open(os.path.join(d, f), encoding="utf-8").read()
            # drop comments (## doc lines and trailing # comments outside strings are rare in literals)
            code = "\n".join(l for l in code.split("\n") if not l.lstrip().startswith("#"))
            for m in LIT.finditer(code):
                s = m.group(1) if m.group(1) is not None else m.group(2)
                if s is None or not HANGUL.search(s):
                    continue
                s = s.replace('\\n', "\n").replace('\\"', '"')
                out.add(templ(s))
    # guide-target labels from the Blender level markers (shown on prompts / guide)
    mk = json.load(open(os.path.join(ROOT, "game", "assets", "level", "level_markers.json"), encoding="utf-8"))
    for info in mk.get("guide_info", {}).values():
        if HANGUL.search(info.get("label", "")):
            out.add(info["label"])
    for c in "ABC":                      # Endings.heading() pieces
        out.add("엔딩 " + c)
    return sorted(out)


if __name__ == "__main__":
    ss = strings()
    os.makedirs(os.path.join(ROOT, "game", "i18n"), exist_ok=True)
    json.dump(ss, open(os.path.join(ROOT, "game", "i18n", "source_strings.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=0)
    print(len(ss), "strings", sum(len(s) for s in ss), "chars")
