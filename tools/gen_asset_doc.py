"""Regenerate the asset tables in docs/ASSETS.md from game/assets/models/asset_manifest.json.

Run after blender/build_assets.py:  python3 tools/gen_asset_doc.py
Everything above the "## 에셋" heading (licences, notes) is kept as written.
"""
import json, os
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
DOC = os.path.join(ROOT, "docs", "ASSETS.md")
CATS = [("hall", "메인 홀"), ("counter", "카운터"), ("kitchen", "주방"), ("food", "식재료 · 조리 상태"),
        ("rooms", "화장실 · 흡연실 · 창고 · 전기실 · 문 · 외부")]

man = json.load(open(os.path.join(ROOT, "game", "assets", "models", "asset_manifest.json")))
doc = open(DOC, encoding="utf-8").read()
head = doc[:doc.index("## 에셋 (")]
out = [head + f"## 에셋 ({len(man)}종)\n",
       "모든 에셋: 실제 치수(m), 바닥 중앙 피벗, 정면 −Y(Blender) · UV(실측 텍셀 밀도 박스 투영 / 인쇄물은 0~1 데칼) · PBR 재질 · 충돌체(`-colonly`) 포함 glTF.\n"]
for cat, title in CATS:
    names = [n for n in man if man[n]["category"] == cat]
    out.append(f"\n### {title} ({len(names)})\n\n| 에셋 | 크기 (m) | 삼각형 | 설명 |\n| --- | --- | --- | --- |")
    for n in names:
        a = man[n]
        sz = a["size"]
        out.append(f"| `{n}` | {sz[0]:.2f}×{sz[1]:.2f}×{sz[2]:.2f} | {a['tris']} | {a.get('desc', '')} |")
chars = json.load(open(os.path.join(ROOT, "game", "assets", "models", "characters", "characters.json"), encoding="utf-8"))
out.append(f"\n### 인물 (NPC, {len(chars)}명)\n\n공용 휴머노이드 뼈대(20 본) + 거리 기반 스킨 가중치 + 애니메이션 11종 "
           "(`idle, walk, talk, pay, sit, sit_type, sit_eat, sit_call, sit_nod, sit_down, stand_up`). "
           "`blender/characters.py`·`animations.py`가 원본, `game/assets/models/characters/<id>.gltf`.\n\n| id | 이름 | 키 (m) | 삼각형 |\n| --- | --- | --- | --- |")
for cid, c in chars.items():
    out.append(f"| `{cid}` | {c['label']} | {c['height']:.2f} | {c['tris']} |")
open(DOC, "w", encoding="utf-8").write("\n".join(out) + "\n")
print("ASSETS.md:", len(man), "assets")
