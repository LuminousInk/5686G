"""Build the armoured salvage pickup: an original vehicle modelled, painted and exported by script.

blender -b --python tools/asset-pipeline/build_truck.py -- [--clay out/stem] [--shots out/stem] [--views front,rear] [--list 40]
Writes truck.gltf and its textures under src/archive/vehicle. Metres, +Y up, the truck drives toward +Z.
"""
import hashlib
import json
import math
from pathlib import Path
import random
import sys

import bpy
from mathutils import Matrix

sys.path.insert(0,str(Path(__file__).parent))
import build_truck_armor as armor
import build_truck_bake as bake
import build_truck_cargo as cargo
import build_truck_chassis as chassis
import build_truck_gun as gun
import build_truck_kit as kit
import build_truck_shell as shell
import build_truck_skin as skin
import build_truck_wheel as wheel

ARGS = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
OPT = dict(zip(ARGS[::2],ARGS[1::2]))
TARGET = Path(OPT.get("--out",Path(__file__).resolve().parents[2]/"src/archive/vehicle"))/"truck"
SIZES = {"body":2048,"gear":2048,"wheel":1024,"gun":1024}
PLACE = {"Body":((0,0,0),(0,0,0)),"Wheel":((0,0,0),(0,0,0)),"RoofGun":((0,2.225,-.62),(0,0,0)),"GunPitch":((0,2.465,-.62),(0,0,0)),"SteeringWheel":((.42,1.242,.606),(28.3,0,0))}
EMPTY = {"HoodMount":(0,1.40,1.72),"BumperMount":(0,.64,2.90),"Exhaust":(-.80,2.19,-1.03),"HeadlampL":(.752,1.005,2.40),"HeadlampR":(-.752,1.005,2.40)}
VIEWS = {"front":((4.0,2.2,5.6),(0,.95,.15),42),"rear":((-4.3,2.9,-5.2),(0,1.05,-.1),42),"side":((8.4,1.5,0),(0,1.12,0),46),"other":((-4.6,1.7,5.0),(0,1.0,.2),42),
    "wheel":((2.6,.85,2.7),(.9,.55,1.7),50),"nose":((1.0,1.5,5.2),(0,1.05,2.3),50),"cab":((2.6,2.0,1.9),(.3,1.5,.2),45),"gun":((1.6,3.0,.7),(0,2.35,-.4),50),"load":((-1.7,3.1,-4.2),(0,1.4,-1.5),45),"left":((-8.4,1.5,0),(0,1.12,0),46),"back":((1.4,1.7,-5.6),(0,1.1,-2),45)}


def seat(ob):
    at,turn = PLACE[ob["node"]]
    return Matrix.Translation(kit.g(at))@kit.spin(turn).to_4x4()


def assemble(objects):
    groups = {}
    for ob in objects:
        if not ob.get("spare"):
            groups.setdefault(ob["node"],[]).append(ob)
    nodes = {}
    for name,parts in groups.items():
        home = seat(parts[0])
        for ob in parts:
            ob.data.transform(home.inverted()@ob.matrix_world)
            ob.matrix_world = Matrix()
            ob.data.color_attributes.remove(ob.data.color_attributes["Tag"])
        bake.pick(parts)
        bpy.ops.object.join()
        ob = bpy.context.view_layer.objects.active
        ob.name = ob.data.name = name
        ob.matrix_world = home
        nodes[name] = ob
    for name,at in EMPTY.items():
        ob = bpy.data.objects.new(name,None)
        bpy.context.scene.collection.objects.link(ob)
        ob.location = kit.g(at)
        nodes[name] = ob
    bpy.context.view_layer.update()
    if "RoofGun" in nodes:
        nodes["GunPitch"].parent = nodes["RoofGun"]
        nodes["GunPitch"].matrix_parent_inverse = Matrix()
        nodes["GunPitch"].matrix_basis = nodes["RoofGun"].matrix_world.inverted()@seat(nodes["GunPitch"])
    return nodes


def show(nodes, stem):
    source = nodes["Wheel"]
    for x,z in ((.86,1.70),(.86,-1.65),(-.86,1.70),(-.86,-1.65)):
        copy = source.copy()
        bpy.context.scene.collection.objects.link(copy)
        copy.matrix_world = Matrix.Translation(kit.g((x,.46,z)))@Matrix.Rotation(math.pi if x<0 else 0,4,"Z")@Matrix.Rotation(z,4,"X")
    source.location = (0,0,-50)
    wanted = OPT.get("--views")
    bake.preview({k:v for k,v in VIEWS.items() if not wanted or k in wanted.split(",")},stem)


def main():
    random.seed(23)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    shell.build()
    armor.build()
    cargo.build()
    chassis.build()
    wheel.build()
    gun.build()
    objects = list(kit.PARTS)
    bake.triangles(objects)
    clay = "--clay" in OPT
    if not clay:
        for atlas,size in SIZES.items():
            bake.unwrap([ob for ob in objects if ob["atlas"]==atlas],3/size)
            print("UNWRAPPED",atlas,flush=True)
    everything = objects+bake.realise()
    count = {}
    for ob in everything:
        if not ob.get("spare"):
            count[ob["node"]] = count.get(ob["node"],0)+len(ob.data.polygons)
    print("TRIANGLES",count,sum(count.values()),flush=True)
    if "--list" in OPT:
        rows = {}
        for ob in everything:
            key = ob["node"]+" "+ob.name.rstrip("0123456789-._")
            rows[key] = rows.get(key,0)+len(ob.data.polygons)
        for key,value in sorted(rows.items(),key=lambda r: -r[1])[:int(OPT["--list"])]:
            print(value,key)
        return
    for ob in everything:
        ob.matrix_world = seat(ob)@ob.matrix_world
    if clay:
        for ob in everything:
            number = round(ob.data.color_attributes["Tag"].data[0].color[0]*32)
            ob.data.materials.append(skin.clay(kit.PAINTS[number]))
        show(assemble(everything),OPT["--clay"])
        return
    kit_parts = bake.probe()
    TARGET.parent.mkdir(parents=True,exist_ok=True)
    units,copies = {},everything[len(objects):]
    # Bake one merged stand-in per atlas; the copies only cast occlusion.
    stand = {atlas:bake.stand_in("Bake_"+atlas,[ob for ob in objects if ob["atlas"]==atlas],kit_parts[0]) for atlas in SIZES}
    extra = {here:bake.stand_in("Copies%d" % here,[ob for ob in copies if (ob["node"]=="Wheel")==here],kit_parts[0]) for here in (False,True)}
    for ob in everything:
        ob.hide_render = True
    for atlas,size in SIZES.items():
        for other,ob in stand.items():
            ob.hide_render = (other=="wheel")!=(atlas=="wheel")
        for here,ob in extra.items():
            ob.hide_render = here!=(atlas=="wheel")
        known = bake.facts([stand[atlas]],size,kit_parts)
        print("MISPLACED",atlas,*bake.audit(stand[atlas],known),flush=True)
        pictures = skin.paint(known,atlas,kit.DRIPS)
        if atlas=="gear":
            # Cage, chassis and cargo ship at half size to spare phone memory.
            pictures = {key:(data[::2,::2]+data[1::2,::2]+data[::2,1::2]+data[1::2,1::2])/4 for key,data in pictures.items()}
        units[atlas] = bake.surface(TARGET,atlas,pictures)
        print("PAINTED",atlas,flush=True)
    for ob in (*stand.values(),*extra.values()):
        bpy.data.objects.remove(ob)
    for ob in everything:
        ob.hide_render = False
        ob.data.materials.clear()
        ob.data.materials.append(units[ob["atlas"]])
    nodes = assemble(everything)
    bake.pick(list(nodes.values()))
    bpy.ops.export_scene.gltf(filepath=str(TARGET)+".gltf",export_format="GLTF_SEPARATE",use_selection=True,export_yup=True,export_tangents=True,export_image_format="AUTO",export_keep_originals=True)
    # Godot watches only the .gltf text, so stamp it with the geometry it points to.
    sheet = json.loads(TARGET.with_suffix(".gltf").read_text())
    sheet["asset"]["extras"] = {"geometry":hashlib.md5(TARGET.with_suffix(".bin").read_bytes()).hexdigest()}
    TARGET.with_suffix(".gltf").write_text(json.dumps(sheet,indent="\t"))
    print("EXPORTED",TARGET,flush=True)
    if "--shots" in OPT:
        show(nodes,OPT["--shots"])


main()
