"""Build every NPC: rig + skinned mesh + shared animation set → glTF per character.

Run:  python3 blender/build_characters.py
Out:  blender/source/characters.blend
      game/assets/models/characters/<id>.gltf  (skin + animations as named clips)
      game/assets/models/characters/characters.json
"""
import json, os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "lib"), HERE]
import bpy
import bl
from characters import CHARACTERS, build
from animations import bake_all, ANIMS

OUT = os.path.join(bl.ROOT, "game", "assets", "models", "characters")


def export(rig, mesh, path):
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    rig.select_set(True)
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = rig
    texdir = os.path.join(bl.ROOT, "game", "assets", "textures", "gltf")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLTF_SEPARATE", use_selection=True,
                              export_texture_dir=os.path.relpath(texdir, os.path.dirname(path)),
                              export_yup=True, export_apply=False, export_skins=True, export_animations=True,
                              export_animation_mode="NLA_TRACKS", export_force_sampling=True, export_frame_step=1,
                              export_def_bones=False, export_lights=False, export_cameras=False, export_image_format="AUTO")


def main():
    t0 = time.time()
    bl.reset()
    root = bl.collection("CHARACTERS")
    os.makedirs(OUT, exist_ok=True)
    meta = {}
    for i, spec in enumerate(CHARACTERS):
        coll = bl.collection("C_" + spec["id"], root)
        rig, mesh = build(spec, coll)
        anims = bake_all(rig, spec["h"] / 1.72)
        export(rig, mesh, os.path.join(OUT, spec["id"] + ".gltf"))
        tris = sum(len(p.vertices) - 2 for p in mesh.data.polygons)
        meta[spec["id"]] = dict(label=spec["label"], height=spec["h"], sex=spec["sex"], tris=tris, anims=anims,
                                loops=[a[0] for a in ANIMS if a[3]])
        rig.location.x = i * 0.9          # spread out in the .blend for review
        print(f"  {spec['id']:14s} {spec['label']:8s} {tris:5d} tris", flush=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "source", "characters.blend"))
    json.dump(meta, open(os.path.join(OUT, "characters.json"), "w"), ensure_ascii=False, indent=1)
    print(f"built {len(meta)} characters in {time.time() - t0:.1f}s")


if __name__ == "__main__":
    main()
