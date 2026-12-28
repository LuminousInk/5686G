"""One finished person from a Microsoft Rocketbox avatar (MIT): humanoid bone names, clips, weathered maps, one GLB.

blender -b -P build_people.py -- --who vance --sex f --body X.fbx --skins DIR --clips DIR --raider raider.gltf --out DIR
people_clips.py makes the clips, people_skins.py the maps. Metres, +Y up, +Z forward, feet on zero.
"""
from itertools import permutations, product
import json
from pathlib import Path
import struct
import sys

import bpy
from mathutils import Matrix, Vector
import numpy as np

sys.path.insert(0,str(Path(__file__).parent))
ARGS = sys.argv[sys.argv.index("--")+1:]
OPT = dict(zip(ARGS[::2],ARGS[1::2]))
WHO = OPT["--who"]
OUT = Path(OPT["--out"])/(WHO+".glb")
CLIPS = Path(OPT["--clips"])
RATE = 15
TRIS = int(OPT.get("--tris",9800))
F = OPT["--sex"]+"_"
SURE = "self-assured" if OPT["--sex"]=="f" else "self_assured"
# clip: (source, seconds, loops)
TABLE = {
    "idle":(F+"idle_neutral_01",8,1),"idle2":(F+"idle_breathe_01",8,1),"idle3":(F+"idle_waiting_01",8,1),
    "talk":(F+"gestic_talk_neutral_01",8,1),"talk2":(F+"gestic_talk_relaxed_01",8,1),"talk3":(F+"gestic_talk_%s_01" % SURE,8,1),
    "listen":(F+"gestic_listen_neutral_01",6,1),"walk":(F+"walk_neutral",9,1),"run":(F+"run_neutral",9,1),
    "sit":(F+"sit_chair_idle_neutral_01",8,1),"work":(F+"work_table",8,1),"work2":(F+"work_mid",8,1),
    "cower":(F+"crouch_idle",6,1),"nervous":(F+"idle_nervous_01",7,1),"wave":(F+"wave_01",6,0),"look":(F+"idle_look_around_01",8,1),
    "aim":("ual_Pistol_Aim_Neutral",3,1),"attack":("ual_Pistol_Shoot",3,0),"stagger":("ual_Hit_Chest",3,0),
    "die":("ual_Death01",5,0),"fix":("ual_Fixing_Kneeling",8,1),
}
FACE = {"MBottomLip":"Jaw","MTongue":"Jaw","LMouthBottom":"Jaw","RMouthBottom":"Jaw"}

bpy.ops.wm.read_factory_settings(use_empty=True)
CUBE = []
for order in permutations(range(3)):
    for signs in product((1,-1),repeat=3):
        m = np.zeros((3,3))
        for i,o in enumerate(order):
            m[o,i] = signs[i]
        if np.linalg.det(m)>0:
            CUBE.append(m)


def unit(m):
    return np.array(m.to_3x3().normalized())


def biped():
    # people_clips.py runs on import, so its table is read from the text.
    text = (Path(__file__).parent/"people_clips.py").read_text()
    space = {}
    exec(text[text.index("SIDES ="):text.index("def turns")],space)
    return space["BIPED"]


def reference():
    """Rest axes of the raider: the bone directions the ragdoll and the other clips were tuned on."""
    path = Path(OPT["--raider"])
    g = json.loads(path.read_text())
    skin = g["skins"][0]
    a = g["accessors"][skin["inverseBindMatrices"]]
    v = g["bufferViews"][a["bufferView"]]
    raw = np.frombuffer(path.with_suffix(".bin").read_bytes(),np.float32,a["count"]*16,v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,4,4)
    up = np.array([[1,0,0],[0,0,-1],[0,1,0]])
    return {g["nodes"][j]["name"]:up@np.linalg.inv(m.T)[:3,:3] for j,m in zip(skin["joints"],raw)}


def build():
    names = biped()
    bpy.ops.import_scene.fbx(filepath=OPT["--body"])
    old = next(o for o in bpy.data.objects if o.type=="ARMATURE")
    mesh = next(o for o in bpy.data.objects if o.type=="MESH" and "hipoly" in o.name)
    old.data.pose_position = "REST"
    like = reference()
    scale = float(OPT.get("--height",1))
    rest,turn = {},{}
    for source,name in names.items():
        bone = old.data.bones.get(source)
        if not bone:
            continue
        w = old.matrix_world@bone.matrix_local
        axes = unit(w)
        # Along the bone is the biped's X, except in the feet, which point down there.
        fits = [q for q in CUBE if "Foot" in name or "Toes" in name or q[0,1]==1]
        aim = like.get(name,like["Head"])
        turn[name] = max(fits,key=lambda q:np.trace((axes@q).T@aim))
        rest[name] = (axes@turn[name],np.array(w.translation)*scale)
    parent = {names[b.name]:chain(b,names) for b in old.data.bones if b.name in names}
    for side in ("Left","Right"):
        parent[side+"Shoulder"] = "UpperChest"
        parent[side+"UpperLeg"] = "Hips"
    # The mesh, in metres and standing still.
    bpy.context.view_layer.update()
    mesh.data.transform(Matrix.Scale(scale,4)@mesh.matrix_world)
    for m in list(mesh.modifiers):
        mesh.modifiers.remove(m)
    mesh.parent = None
    mesh.matrix_world = Matrix.Identity(4)
    skin(mesh,names)
    rig = bpy.data.objects.new("Skeleton",bpy.data.armatures.new("Skeleton"))
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    made = {}
    for name in rest:
        made[name] = rig.data.edit_bones.new(name)
        made[name].tail = (0,.05,0)
        made[name].matrix = Matrix.Translation(Vector(rest[name][1]))@Matrix(rest[name][0].tolist()).to_4x4()
        made[name].length = .05
    for name,up in parent.items():
        if up:
            made[name].parent = made[up]
    bpy.ops.object.mode_set(mode="OBJECT")
    for o in [o for o in bpy.data.objects if o not in (rig,mesh)]:
        bpy.data.objects.remove(o)
    for a in list(bpy.data.actions):
        bpy.data.actions.remove(a)
    mesh.name = mesh.data.name = "Body"
    mesh.parent = rig
    mesh.modifiers.new("Skeleton","ARMATURE").object = rig
    comb(mesh,rest["Head"][1]+np.array([0,-.01,.07]))
    dust(mesh)
    order = [b.name for b in rig.data.bones]
    order.sort(key=lambda n:depth(n,parent))
    return rig,mesh,rest,turn,parent,order


def chain(bone, names):
    up = bone.parent
    while up and up.name not in names:
        up = up.parent
    return names[up.name] if up else None


def depth(name, parent):
    return 0 if not parent[name] else 1+depth(parent[name],parent)


def skin(mesh, names):
    groups = {g.index:g.name for g in mesh.vertex_groups}
    want = {}
    for i,name in groups.items():
        short = name.replace("Bip01 ","")
        want[i] = names.get(name) or FACE.get(short,"Head")
    weights = []
    for v in mesh.data.vertices:
        total = {}
        for g in v.groups:
            total[want[g.group]] = total.get(want[g.group],0)+g.weight
        best = sorted(total.items(),key=lambda p:-p[1])[:4]
        whole = sum(w for _,w in best) or 1
        weights.append([(n,w/whole) for n,w in best])
    mesh.vertex_groups.clear()
    made = {n:mesh.vertex_groups.new(name=n) for n in sorted(set(want.values()))}
    for i,row in enumerate(weights):
        for n,w in row:
            if w>.004:
                made[n].add([i],w,"REPLACE")
    count = sum(len(p.vertices)-2 for p in mesh.data.polygons)
    bpy.context.view_layer.objects.active = mesh
    if count>TRIS:
        m = mesh.modifiers.new("Fewer","DECIMATE")
        m.ratio = TRIS/count
        # Faces and hands keep every triangle.
        keep = mesh.vertex_groups.new(name="Keep")
        for i,row in enumerate(weights):
            fine = sum(w for n,w in row if n in ("Head","Jaw","Neck") or "Hand" in n or any(k in n for k in ("Thumb","Index","Middle","Ring","Little")))
            keep.add([i],1-.85*fine,"REPLACE")
        m.vertex_group = "Keep"
        bpy.ops.object.modifier_apply(modifier=m.name)
        mesh.vertex_groups.remove(mesh.vertex_groups["Keep"])
    print("TRIS",WHO,count,sum(len(p.vertices)-2 for p in mesh.data.polygons))


def comb(mesh, crown):
    """Hair cards are lit as one round head, whichever way each strand was drawn."""
    hair = [i for i,s in enumerate(mesh.material_slots) if "opacity" in s.material.name and "glasses" not in s.material.name]
    cards = [p for p in mesh.data.polygons if p.material_index in hair]
    if not cards or OPT.get("--comb")=="0":
        return
    crown = Vector(crown)
    for p in cards:
        if p.normal.dot(p.center-crown)<0:
            p.flip()
    mesh.data.update()
    normals = [n.vector.copy() for n in mesh.data.corner_normals]
    for p in cards:
        for i in p.loop_indices:
            out = (mesh.data.vertices[mesh.data.loops[i].vertex_index].co-crown).normalized()
            normals[i] = (out*.8+p.normal*.2).normalized()
    mesh.data.normals_split_custom_set(normals)


def dust(mesh):
    """Boots and hems take the colour of the road."""
    layer = mesh.data.color_attributes.new("Color","BYTE_COLOR","CORNER")
    for loop in mesh.data.loops:
        z = mesh.data.vertices[loop.vertex_index].co.z
        k = max(0.0,min(1.0,(.62-z)/.55))
        layer.data[loop.index].color = (1-.20*k,1-.30*k,1-.44*k,1)


def level(way, loops, stride):
    """Walks keep their bob and sway but not their way."""
    way = way.copy()
    t = np.linspace(0,1,len(way))[:,None]
    flat = way[:,:2]
    if stride:
        flat = flat-(flat[-1]-flat[0])*t
    way[:,:2] = flat-(flat.mean(0) if loops else flat[0])
    return way


def limb(name, joint, parent):
    kids = [n for n,p in parent.items() if p==name and n in joint]
    if name=="UpperChest":
        kids = ["Neck"]
    elif name=="Hips":
        kids = ["Spine"]
    elif "Hand" in name:
        kids = [n for n in kids if "Middle" in n]
    return joint[kids[0]]-joint[name] if kids and kids[0] in joint else None


def palm(hand, joint):
    side = hand[:-4]
    y = joint[side+"MiddleProximal"]-joint[hand]
    y = y/np.linalg.norm(y)
    x = joint[side+"IndexProximal"]-joint[side+"LittleProximal"]
    x = x-y*(x@y)
    x = x/np.linalg.norm(x)
    return np.column_stack([x,y,np.cross(x,y)])


def swing(a, b):
    return np.array(Vector(a).normalized().rotation_difference(Vector(b).normalized()).to_matrix())


def clip(spec, rest, turn, parent, order):
    source,seconds,loops = spec
    data = np.load(CLIPS/(source+".npz"))
    names = list(data["names"])
    spin = {n:data["spin"][:,i].astype(np.float64) for i,n in enumerate(names)}
    way = data["way"].astype(np.float64)
    stride = "walk" in source or "run_" in source
    speed = 0.0
    if stride:
        speed = float(np.linalg.norm(way[-1,:2]-way[0,:2])/((len(way)-1)/RATE))
    hips = rest["Hips"][1][2]
    if source.startswith("ual_"):
        joint = {n:data["joint"][i].astype(np.float64) for i,n in enumerate(names)}
        still = {n:data["rest"][i].astype(np.float64) for i,n in enumerate(names)}
        mine = {n:rest[n][1] for n in rest}
        world,fits = {},{}
        for n in order:
            if n not in spin:
                continue
            a,b = limb(n,mine,parent),limb(n,joint,parent)
            fit = np.eye(3)
            if "Hand" in n:
                # Palms rest differently on the two rigs: line up the knuckles too.
                fit = palm(n,joint)@palm(n,mine).T
            elif any(k in n for k in ("Thumb","Index","Middle","Ring","Little")):
                fit = fits[parent[n]]
                if a is not None and b is not None:
                    fit = swing(fit@a,b)@fit
            elif a is not None and b is not None and ("Arm" in n or "Leg" in n):
                fit = swing(a,b)
            fits[n] = fit
            world[n] = spin[n]@still[n].T@fit@rest[n][0]
        way = way*(hips/joint["Hips"][2])
    else:
        world = {n:spin[n]@turn[n] for n in rest if n in spin}
        # The sampled rig stands as tall as its own sex's; the biped root is the hips.
        way = way*(hips/STAND[OPT["--sex"]])
    way = level(way,loops,stride)
    count = len(way)
    want = int(seconds*RATE)+1
    blend = 0
    if count>want+12 and loops:
        blend = 12
        count = want
    elif count>want:
        count = want
    # Joint chain to local turns.
    local = {}
    for n in order:
        up = parent[n]
        rel = rest[n][0] if not up else rest[up][0].T@rest[n][0]
        if n not in world:
            world[n] = (world[up]@rel) if up else np.repeat(rest[n][0][None],len(way),0)
        now = world[n] if not up else world[up].transpose(0,2,1)@world[n]
        local[n] = quats(rel.T@now)
    offset = (way-rest["Hips"][1])@rest["Hips"][0]
    if blend:
        for i in range(blend):
            # The tail melts into what came just before the first frame of the loop: a mirror of the opening.
            k = (i+1)/blend
            k = k*k*(3-2*k)
            j = count-blend+i
            for n in order:
                a,b = local[n][j],local[n][0]
                q = a*(1-k)+(b if a@b>0 else -b)*k
                local[n][j] = q/np.linalg.norm(q)
            offset[j] = offset[j]*(1-k)+offset[0]*k
    return {n:v[:count] for n,v in local.items()},offset[:count],speed


def quats(m):
    q = np.array([Matrix(x.tolist()).to_quaternion() for x in m])
    for i in range(1,len(q)):
        if q[i]@q[i-1]<0:
            q[i] = -q[i]
    return q


def record(rig, name, local, offset):
    action = bpy.data.actions.new(name)
    rig.animation_data_create()
    rig.animation_data.action = action
    frames = np.arange(len(offset),dtype=np.float32)
    def curve(path, index, values, group):
        c = action.fcurves.new(path,index=index,action_group=group)
        c.keyframe_points.add(len(frames))
        co = np.empty(len(frames)*2,np.float32)
        co[0::2],co[1::2] = frames,values
        c.keyframe_points.foreach_set("co",co)
        c.keyframe_points.foreach_set("interpolation",[1]*len(frames))
        c.update()
    for bone,q in local.items():
        rig.pose.bones[bone].rotation_mode = "QUATERNION"
        for i in range(4):
            curve('pose.bones["%s"].rotation_quaternion' % bone,i,q[:,i],bone)
    for i in range(3):
        curve('pose.bones["Hips"].location',i,offset[:,i],"Hips")
    slot = rig.animation_data.action_slot
    rig.animation_data.action = None
    track = rig.animation_data.nla_tracks.new()
    track.name = name
    strip = track.strips.new(name,0,action)
    if slot and strip.action_slot is None:
        strip.action_slot = slot
    track.mute = True


def paint(mesh):
    folder = Path(OPT["--skins"])
    files = {p.stem:p for p in folder.iterdir()}
    for slot in mesh.material_slots:
        part = slot.material.name.split("_",1)[1].split(".")[0]
        part = "head" if "head" in part.lower() else part
        see = part=="opacity" or "glasses" in part
        color = next((files[k] for k in sorted(files) if k.startswith(part) and "color" in k),None)
        bump = next((files[k] for k in sorted(files) if k.startswith(part) and "normal" in k),None)
        m = bpy.data.materials.new(part.title())
        m.use_nodes = True
        tree = m.node_tree
        shader = tree.nodes["Principled BSDF"]
        shader.inputs["Roughness"].default_value = {"head":.62,"opacity":.6,"helmet":.7}.get(part,.88)
        shader.inputs["Metallic"].default_value = 0
        print("PART",WHO,part,color and color.name,bump and bump.name)
        if color:
            tex = tree.nodes.new("ShaderNodeTexImage")
            tex.image = bpy.data.images.load(str(color))
            tree.links.new(tex.outputs["Color"],shader.inputs["Base Color"])
            if see:
                tree.links.new(tex.outputs["Alpha"],shader.inputs["Alpha"])
        if bump:
            tex = tree.nodes.new("ShaderNodeTexImage")
            tex.image = bpy.data.images.load(str(bump))
            tex.image.colorspace_settings.name = "Non-Color"
            node = tree.nodes.new("ShaderNodeNormalMap")
            tree.links.new(tex.outputs["Color"],node.inputs["Color"])
            tree.links.new(node.outputs["Normal"],shader.inputs["Normal"])
        slot.material = m


def seal(path):
    """Cut-out hair instead of sorted glass, and glasses stay glass."""
    raw = path.read_bytes()
    size = struct.unpack("<I",raw[12:16])[0]
    g = json.loads(raw[20:20+size])
    for m in g["materials"]:
        if m["name"].startswith("Opacity"):
            m.update(alphaMode="MASK",alphaCutoff=.42,doubleSided=True)
        elif "Glasses" in m["name"]:
            m.update(alphaMode="BLEND",doubleSided=True)
        else:
            m.pop("alphaMode",None)
            m["doubleSided"] = False
    g["asset"]["copyright"] = "Microsoft Rocketbox (MIT), motions also Quaternius UAL (CC0)"
    text = json.dumps(g,separators=(",",":")).encode()
    text += b" "*(-len(text)%4)
    rest = raw[20+size:]
    path.write_bytes(b"glTF"+struct.pack("<II",2,20+len(text)+len(rest))+struct.pack("<I",len(text))+b"JSON"+text+rest)


STAND = {}
for sex in ("f","m"):
    STAND[sex] = float(np.load(CLIPS/(sex+"_idle_neutral_01.npz"))["way"][:,2].mean())+.004
bpy.context.scene.render.fps = RATE
rig,mesh,rest,turn,parent,order = build()
paint(mesh)
speeds = {}
for name,spec in TABLE.items():
    if not (CLIPS/(spec[0]+".npz")).exists():
        print("MISSING",spec[0])
        continue
    local,offset,speed = clip(spec,rest,turn,parent,order)
    if speed:
        speeds[name] = round(speed,3)
    record(rig,name+("-loop" if spec[2] else ""),local,offset)
print("SPEED",WHO,json.dumps(speeds))
OUT.parent.mkdir(parents=True,exist_ok=True)
bpy.ops.export_scene.gltf(filepath=str(OUT),export_format="GLB",export_animation_mode="NLA_TRACKS",export_force_sampling=True,
    export_optimize_animation_size=True,export_image_format="AUTO",export_yup=True,export_all_influences=False,
    export_vertex_color="ACTIVE",export_all_vertex_colors=False,export_def_bones=False)
seal(OUT)
print("DONE",WHO,OUT.stat().st_size)
