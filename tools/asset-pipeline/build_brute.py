"""The finished "Troll Mauler" by piacenti (CC-BY 3.0, OpenGameArt) as characters2/brute.glb.

blender -b -P build_brute.py -- troll.blend CLIPS_DIR OUT.glb [height]
Body, paint and rig are the author's. Motions are Quaternius' UAL1 (CC0), sampled by people_clips.py and laid
over the troll's own stance: only the change from the source's idle is copied, so the hunch and the wide arms stay.
"""
import json
from pathlib import Path
import struct
import sys

import bpy
from mathutils import Matrix, Vector
import numpy as np

SOURCE,CLIPS,OUT = sys.argv[sys.argv.index("--")+1:][:3]
HEIGHT = float((sys.argv[sys.argv.index("--")+1:]+["2.7"])[3])
RATE = 15
# clip: source, pace, share of the arm swing, loops
TABLE = {"idle":("Idle_Loop",.7,1.2,1),"walk":("Walk_Loop",.8,.8,1),"run":("Jog_Fwd_Loop",.85,.8,1),"attack":("Punch_Cross",.8,1,0),
    "attack2":("Sword_Attack",.75,1,0),"pain":("Hit_Chest",.8,1,0),"die":("Death01",.85,.8,0)}
BONES = {"Bone":"Hips","Bone.001":"Chest","Bone.002":"UpperChest","Bone.003":"Head"}
for s,side in (("L","Left"),("R","Right")):
    BONES.update({"shoulder."+s:side+"Shoulder","arm."+s:side+"UpperArm","forearm."+s:side+"LowerArm","hand."+s:side+"Hand",
        "thigh."+s:side+"UpperLeg","shin."+s:side+"LowerLeg","foot."+s:side+"Foot","foot_tip."+s:side+"Toes"})
FROM = {"Hips":None,"Chest":"Hips","UpperChest":"Chest","Head":"UpperChest"}
for side in ("Left","Right"):
    FROM.update({side+"Shoulder":"UpperChest",side+"UpperArm":side+"Shoulder",side+"LowerArm":side+"UpperArm",side+"Hand":side+"LowerArm",
        side+"UpperLeg":"Hips",side+"LowerLeg":side+"UpperLeg",side+"Foot":side+"LowerLeg",side+"Toes":side+"Foot"})

bpy.ops.wm.open_mainfile(filepath=SOURCE,load_ui=False,use_scripts=False)
old = bpy.data.objects["Armature"]
old.data.pose_position = "REST"
bpy.context.view_layer.update()
parts = [bpy.data.objects[n] for n in ("med","cloth","cloth.001","eye med")]
low = min((o.matrix_world@v.co).z for o in parts[:1] for v in o.data.vertices)
high = max((o.matrix_world@v.co).z for o in parts[:1] for v in o.data.vertices)
fit = Matrix.Scale(HEIGHT/(high-low),4)@Matrix.Translation((0,-.2,-low))
rest = {}
for source,name in BONES.items():
    m = fit@old.matrix_world@old.data.bones[source].matrix_local
    rest[name] = (np.array(m.to_3x3().normalized()),np.array(m.translation))
scene = bpy.context.scene
rig = bpy.data.objects.new("Brute",bpy.data.armatures.new("Brute"))
scene.collection.objects.link(rig)
for o in bpy.data.objects:
    o.select_set(False)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")
made = {}
for name in FROM:
    b = made[name] = rig.data.edit_bones.new("b_"+name)
    b.tail = (0,.1,0)
    b.matrix = Matrix.Translation(Vector(rest[name][1]))@Matrix(rest[name][0].tolist()).to_4x4()
    b.length = .12
    if FROM[name]:
        b.parent = made[FROM[name]]
bpy.ops.object.mode_set(mode="OBJECT")

folder = Path(bpy.app.tempdir)
def picture(name, size, tone=None):
    image = bpy.data.images[name]
    image.scale(size,size)
    if tone:
        px = np.empty(size*size*4,np.float32)
        image.pixels.foreach_get(px)
        px = px.reshape(-1,4)
        shade = np.empty(size*size*4,np.float32)
        dark = bpy.data.images[tone]
        dark.scale(size,size)
        dark.pixels.foreach_get(shade)
        grey = px[:,:3]@np.array([.3,.59,.11],np.float32)
        # Sallow, sun-cured hide instead of pink, with the author's own occlusion worked in.
        px[:,:3] = (grey[:,None]*.45+px[:,:3]*.55)*np.array([.74,.70,.60])*(.35+.65*shade.reshape(-1,4)[:,:1])
        image.pixels.foreach_set(px.ravel())
    image.pack()
    return image


def paint(name, color, bump, rough):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    tree = m.node_tree
    shader = tree.nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = rough
    tex = tree.nodes.new("ShaderNodeTexImage")
    tex.image = color
    tree.links.new(tex.outputs["Color"],shader.inputs["Base Color"])
    if name=="Rag":
        tree.links.new(tex.outputs["Alpha"],shader.inputs["Alpha"])
    if bump:
        tex = tree.nodes.new("ShaderNodeTexImage")
        tex.image = bump
        bump.colorspace_settings.name = "Non-Color"
        node = tree.nodes.new("ShaderNodeNormalMap")
        tree.links.new(tex.outputs["Color"],node.inputs["Color"])
        tree.links.new(node.outputs["Normal"],shader.inputs["Normal"])
    m.use_backface_culling = name!="Rag"
    return m


def tatter(name, size):
    """Cloth colour runs on under the cut edge, and the sheet's own border is clear."""
    image = bpy.data.images[name]
    image.scale(size,size)
    px = np.empty(size*size*4,np.float32)
    image.pixels.foreach_get(px)
    px = px.reshape(size,size,4)
    solid = px[...,3]>.9
    fill = np.median(px[solid][:,:3],0)
    white = px[...,:3].min(-1)>.45
    px[~solid|white,:3] = fill
    px[...,3] = np.where(white,0,px[...,3])
    px[:4],px[-4:],px[:,:4],px[:,-4:] = [np.append(fill,0)]*4
    px[...,:3] *= np.array([.80,.78,.74])
    image.pixels.foreach_set(px.ravel())
    image.pack()
    return image


hide = paint("Hide",picture("troll_baseTexBaked.png",1024,"troll_occlusion.png"),picture("troll_normals.png",1024),.72)
rag = paint("Rag",tatter("cloth uv.png",512),picture("cloth uv_NRM.png",512),.95)
eye = paint("Eye",picture("Material Diffuse Color",128),None,.2)
for o,m in zip(parts,(hide,rag,rag,eye)):
    names = {g.index:g.name for g in o.vertex_groups}
    rows = []
    for v in o.data.vertices:
        row = {}
        for g in v.groups:
            n = names[g.group]
            if n in BONES or n=="Bone.004":
                n = BONES.get(n,"Hips")
                row[n] = row.get(n,0)+g.weight
        best = sorted(row.items(),key=lambda p:-p[1])[:4] or [("Hips" if o!=parts[3] else "Head",1)]
        whole = sum(w for _,w in best) or 1
        rows.append([(n,w/whole) for n,w in best])
    o.data.transform(fit@o.matrix_world)
    o.modifiers.clear()
    o.parent = None
    o.matrix_world = Matrix.Identity(4)
    o.vertex_groups.clear()
    groups = {n:o.vertex_groups.new(name="b_"+n) for n in FROM}
    for i,row in enumerate(rows):
        for n,w in row:
            groups[n].add([i],w,"REPLACE")
    o.data.materials.clear()
    o.data.materials.append(m)
    for p in o.data.polygons:
        p.use_smooth = True
        p.material_index = 0
    o.hide_set(False)
    o.hide_viewport = False
    o.select_set(True)
body = parts[0]
bpy.context.view_layer.objects.active = body
bpy.ops.object.join()
body.name = body.data.name = "Body"
m = body.modifiers.new("Fewer","DECIMATE")
m.ratio = min(1,9900/sum(len(p.vertices)-2 for p in body.data.polygons))
bpy.ops.object.modifier_apply(modifier=m.name)
print("BRUTE tris",sum(len(p.vertices)-2 for p in body.data.polygons))
for o in list(bpy.data.objects):
    if o not in (rig,body):
        bpy.data.objects.remove(o)
for a in list(bpy.data.actions):
    bpy.data.actions.remove(a)
body.parent = rig
body.modifiers.new("Rig","ARMATURE").object = rig

spots = np.array([v.co for v in body.data.vertices])
share = np.zeros((len(spots),len(FROM)),np.float32)
column = {body.vertex_groups["b_"+n].index:i for i,n in enumerate(FROM)}
for i,v in enumerate(body.data.vertices):
    for g in v.groups:
        share[i,column[g.group]] = g.weight


def source(name):
    d = np.load(Path(CLIPS)/("ual_"+name+".npz"))
    return {n:d["spin"][:,i].astype(np.float64) for i,n in enumerate(d["names"])},d["way"].astype(np.float64)


def part(m, k):
    q = Matrix(m.tolist()).to_quaternion()
    return np.array(Matrix.Identity(3).to_quaternion().slerp(q,k).to_matrix()) if k<=1 else np.array(q.to_matrix())


still,stand = source("Idle_Loop")
scene.render.fps = RATE
rig.animation_data_create()
for clip,(name,pace,arms,loops) in TABLE.items():
    spin,way = source(name)
    size = HEIGHT*.42/stand[0,2]
    count = len(way)
    # Walks and runs are in place already; the pace is stretched for the weight.
    frames = np.arange(count)/pace
    want = int(np.ceil(frames[-1]))+1
    keys = {n:[] for n in FROM}
    places = []
    for f in range(want):
        at = min(count-1,int(round(f*pace)))
        world,spot = {},{}
        for n,up in FROM.items():
            turn = spin[n][at]@still[n][0].T
            if "Arm" in n or "Hand" in n or "Shoulder" in n:
                turn = part(turn,arms)
            world[n] = turn@rest[n][0]
            if up:
                spot[n] = spot[up]+world[up]@rest[up][0].T@(rest[n][1]-rest[up][1])
            else:
                spot[n] = rest[n][1]+(way[at]-stand[0])*size
        # No sole under the road and none hanging over it.
        height = np.zeros(len(spots))
        for i,n in enumerate(FROM):
            use = share[:,i]>0
            height[use] += share[use,i]*((spots[use]-rest[n][1])@(world[n]@rest[n][0].T).T+spot[n])[:,2]
        lift = -np.percentile(height,.3)
        if clip=="run":
            lift = max(lift,0) if lift>0 else lift*.5
        for n,up in FROM.items():
            rel = rest[up][0].T@rest[n][0] if up else rest[n][0]
            now = world[up].T@world[n] if up else world[n]
            q = np.array(Matrix((rel.T@now).tolist()).to_quaternion())
            if keys[n] and q@keys[n][-1]<0:
                q = -q
            keys[n].append(q)
        places.append(rest["Hips"][0].T@(spot["Hips"]+np.array([0,0,lift])-rest["Hips"][1]))
    action = bpy.data.actions.new(clip)
    rig.animation_data.action = action
    for n in FROM:
        bone = rig.pose.bones["b_"+n]
        bone.rotation_mode = "QUATERNION"
        for f,q in enumerate(keys[n]):
            bone.rotation_quaternion = q
            bone.keyframe_insert("rotation_quaternion",frame=f)
    bone = rig.pose.bones["b_Hips"]
    for f,p in enumerate(places):
        bone.location = p
        bone.keyframe_insert("location",frame=f)
    slot = rig.animation_data.action_slot
    rig.animation_data.action = None
    track = rig.animation_data.nla_tracks.new()
    track.name = clip+("-loop" if loops else "")
    strip = track.strips.new(clip,0,action)
    if strip.action_slot is None:
        strip.action_slot = slot
    track.mute = True
    print("BRUTE",clip,want)
Path(OUT).parent.mkdir(parents=True,exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT,export_format="GLB",export_animation_mode="NLA_TRACKS",export_force_sampling=True,export_image_format="AUTO")
raw = Path(OUT).read_bytes()
size = struct.unpack("<I",raw[12:16])[0]
g = json.loads(raw[20:20+size])
for m in g["materials"]:
    m.pop("alphaMode",None)
    if m["name"]=="Rag":
        m.update(alphaMode="MASK",alphaCutoff=.5,doubleSided=True)
g["asset"]["copyright"] = "Troll Mauler by piacenti, CC-BY 3.0; motions Quaternius UAL1, CC0"
text = json.dumps(g,separators=(",",":")).encode()
text += b" "*(-len(text)%4)
Path(OUT).write_bytes(b"glTF"+struct.pack("<II",2,len(raw)-size+len(text))+struct.pack("<I",len(text))+b"JSON"+text+raw[20+size:])
