"""Build the settlement's scrap-made building pieces and their build-bar icons as original art.

blender -b --python tools/asset-pipeline/build_scrap_kit.py -- [--only trim|shell|far|works|icons|<id>] [--preview out.png]
Writes src/archive/build/<id>.gltf and icons/<id>.png. Metres, +Y up, fronts toward +Z, origin on the ground.
"""
import hashlib
import json
from pathlib import Path
import sys

import bpy

HERE = Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
ARGS = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
OPT = dict(zip(ARGS[::2],ARGS[1::2]))
OUT = HERE.parents[1]/"src/archive/build"
ONLY = OPT.get("--only","")

if ONLY in ("","trim"):
    import build_scrap_trim
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build_scrap_trim.bake_trim(OUT/"scrap",int(OPT.get("--size",2048)))

import build_scrap_far as far
import build_scrap_view as view
import build_scrap_walls as walls
import build_scrap_yard as yard

# Same footprint and edges as the plain wall, for breaking up long runs.
SPARE = {"wall_b":lambda: walls.wall(1),"wall_c":lambda: walls.wall(2)}
SHELL = {"floor":walls.floor,"foundation":walls.foundation,"wall":walls.wall,"wall_window":walls.wall_window,"doorway":walls.doorway,
    "half_wall":walls.half_wall,"roof":walls.roof,"stairs":yard.stairs,"fence":yard.fence,"post":yard.post,"gate_door":yard.gate_door,
    "barricade":yard.barricade,"corrugated_wall":yard.corrugated_wall,"bed":yard.bed,"crate_box":yard.crate_box,"campfire":yard.campfire}


def export(objects, name):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+".gltf")),export_format="GLTF_SEPARATE",use_selection=True,export_yup=True,
        export_tangents=True,export_vertex_color="ACTIVE",export_all_vertex_colors=False)
    # The engine only watches the text file, so it carries a stamp of the binary beside it.
    path = OUT/(name+".gltf")
    words = json.loads(path.read_text())
    words["asset"]["extras"] = {"stamp":hashlib.md5(path.with_suffix(".bin").read_bytes()).hexdigest()}
    path.write_text(json.dumps(words,separators=(",",":")))


for name,build in {**SHELL,**SPARE,**far.FAR}.items():
    if ONLY not in ("","shell",name) and not (ONLY=="far" and name in far.FAR):
        continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    ob = build().mesh(view.sheet(OUT/"scrap"),view.embers())
    view.report(name,[ob])
    export([ob],name)

import build_scrap_works as works

if ONLY in ("","works"):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for name,objects in works.bake_works(OUT/"works",int(OPT.get("--size",2048))).items():
        if name=="auto_turret":
            objects = works.rig(objects)
        if name=="light":
            objects[1].data.materials.clear()
            objects[1].data.materials.append(view.embers("LampGlow",(1,.62,.27),2.2))
        view.report(name,objects)
        export(objects,name)

import build_scrap_icons

for name in (*SHELL,*works.WORKS):
    if ONLY in ("","icons",name):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        build_scrap_icons.icon(OUT/(name+".gltf"),OUT/"icons"/(name+".png"))
