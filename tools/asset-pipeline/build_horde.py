"""Two more finished bodies for the Ironhide Horde, given the brute's rig names and motions.

blender -b -P build_horde.py -- lank|slab SOURCE.blend CLIPS_DIR OUT.glb
lank: "Skinny Troll" by piacenti (CC-BY 3.0, OpenGameArt). slab: "Fatty" by Drummyfish (CC0, OpenGameArt).
Bodies, faces and paint are the authors'. The arms are brought down and the hands closed before the new rig goes in.
Motions are Quaternius' UAL1 (CC0), sampled by people_clips.py. Work trousers for the slab are cut from his own surface.
"""
import json
from pathlib import Path
import struct
import sys

import bpy
from mathutils import Matrix, Vector
import numpy as np

KIND,SOURCE,CLIPS,OUT = sys.argv[sys.argv.index("--")+1:][:4]
RATE = 15
SLAB = KIND=="slab"
HEIGHT = 2.35 if SLAB else 2.2
# clip: legs, arms and chest, pace, share of the arm swing, loops
JOG,AIM = "Jog_Fwd_Loop","Pistol_Aim_Neutral"
TABLE = {"idle":("Idle_Loop",None,.7,1.1,1),"walk":("Walk_Loop",None,.85,.9,1),"run":(JOG,None,.85 if SLAB else 1.1,.9,1),
    "march":("Walk_Loop",AIM,.9,1,1),"aim":(AIM,None,1,1,1),"shoot":("Pistol_Shoot",None,1,1,0),"attack":("Punch_Cross",None,.85,1,0),
    "attack2":("Sword_Attack",None,.8,1,0),"pain":("Hit_Chest",None,.9,1,0),"pain2":("Hit_Head",None,.9,1,0),"die":("Death01",None,.9,.8,0)}
FROM = {"Hips":None,"Chest":"Hips","UpperChest":"Chest","Head":"UpperChest"}
for side in ("Left","Right"):
    FROM.update({side+"Shoulder":"UpperChest",side+"UpperArm":side+"Shoulder",side+"LowerArm":side+"UpperArm",side+"Hand":side+"LowerArm",
        side+"UpperLeg":"Hips",side+"LowerLeg":side+"UpperLeg",side+"Foot":side+"LowerLeg",side+"Toes":side+"Foot"})
WHERE = {}
if SLAB:
    MESH,CLOTH = "fat man",None
    WHERE = {"back lower":"Hips","back upper":"UpperChest","head":"Head"}
    for s,side in (("L","Left"),("R","Right")):
        WHERE.update({"hand upper."+s:side+"UpperArm","hand lower."+s:side+"LowerArm","palm."+s:side+"Hand",
            "leg upper."+s:side+"UpperLeg","leg lower."+s:side+"LowerLeg","foot."+s:side+"Foot"})
    FINGERS = {f"finger {i} {p}.{s}":side+"Hand" for s,side in (("L","Left"),("R","Right")) for i in range(1,5) for p in ("upper","lower")}
    DOWN,FORE,PALM = (.50,-.02,-.86),(.30,-.42,-.86),(.10,-.42,-.90)
else:
    MESH,CLOTH = "Group58010","Volume97"
    WHERE = {"Bone":"Hips","Bone.001":"Chest","Bone.002":"UpperChest","Bone.003":"Head"}
    FINGERS = {}
    for s,side in (("L","Left"),("R","Right")):
        t = "Bone.002_"+s
        WHERE.update({"Bone.004" if s=="L" else "Bone.005":side+"Shoulder",t+".001":side+"UpperArm",t+".002":side+"LowerArm",
            "Bone_"+s+".001":side+"UpperLeg","Bone_"+s+".002":side+"LowerLeg","Bone_"+s+".003":side+"Foot","Bone_"+s+".004":side+"Toes"})
        FINGERS.update({t+".%03d" % i:side+"Hand" for i in range(3,22)})
    DOWN,FORE,PALM = (.30,.04,-.95),(.20,-.36,-.91),(.06,-.42,-.90)

bpy.ops.wm.open_mainfile(filepath=SOURCE,load_ui=False,use_scripts=False)
old = next(o for o in bpy.data.objects if o.type=="ARMATURE")
old.data.pose_position = "REST"
body = bpy.data.objects[MESH]
bpy.context.view_layer.update()
turn = Matrix.Rotation(np.pi,4,"Z") if SLAB else Matrix.Identity(4)
if SLAB:
    for m in list(body.modifiers):
        body.modifiers.remove(m)
    bpy.context.view_layer.objects.active = body
    m = body.modifiers.new("Round","SUBSURF")
    m.levels = 1
    with bpy.context.temp_override(object=body,active_object=body,selected_objects=[body]):
        bpy.ops.object.modifier_apply(modifier=m.name)
else:
    body.modifiers.clear()


def points(o):
    m = turn@o.matrix_world
    return np.array([m@v.co for v in o.data.vertices])


spots = points(body)
low,high = spots[:,2].min(),spots[:,2].max()
size = HEIGHT/(high-low)
base = np.array([0,0,low])
fitted = lambda p: (np.asarray(p,float)-base)*size
spots = fitted(spots)
heads,ways,ups = {},{},{}
for b in old.data.bones:
    m = turn@old.matrix_world
    heads[b.name] = fitted(m@b.head_local)
    way = np.array(m@b.tail_local)-np.array(m@b.head_local)
    ways[b.name] = way/np.linalg.norm(way)
    ups[b.name] = b.parent.name if b.parent else None


def between(a, b):
    a,b = Vector(a).normalized(),Vector(b).normalized()
    return np.array(a.rotation_difference(b).to_matrix())


# Bring the source's spread arms down and close the hands, in one weighted pass.
spin,place = {},{}
for b in old.data.bones:
    n = b.name
    up = ups[n]
    role = WHERE.get(n)
    turned = spin.get(up,np.eye(3))
    if role and role[-3:]=="Arm" or role and "Hand" in role:
        want = DOWN if "Upper" in role else FORE if "Lower" in role else PALM
        turned = between(ways[n],(want[0]*(1 if role[0]=="L" else -1),want[1],want[2]))
    elif n in FINGERS:
        # The slab's palms are bones of their own; the lank one's hang straight off the forearm.
        hand = spin[up]
        thumb = n.startswith("finger 1") or n.split(".")[-1] in ("007","020","021")
        axis = np.cross(ways[n],(0,0,-1)) if not thumb else np.cross(ways[n],(0,.7,-.6))
        turned = hand@np.array(Matrix.Rotation(np.radians(22 if thumb else 62 if SLAB else 48),3,Vector(axis).normalized()))
        if not SLAB and WHERE.get(up):
            straight = between(ways[up],(PALM[0]*(1 if n[9]=="L" else -1),PALM[1],PALM[2]))
            turned = straight@(np.eye(3) if not thumb else np.eye(3))
    spin[n] = turned
    place[n] = heads[n] if up is None else place[up]+spin[up]@(heads[n]-heads[up])


def roles(name):
    while name and name not in WHERE and name not in FINGERS:
        name = ups.get(name)
    return WHERE.get(name) or FINGERS.get(name) or "Hips"


groups = {g.index:g.name for g in body.vertex_groups}
raw = np.zeros((len(spots),len(heads)),np.float32)
cols = list(heads)
for i,v in enumerate(body.data.vertices):
    for g in v.groups:
        if groups.get(g.group) in heads:
            raw[i,cols.index(groups[g.group])] = g.weight
if not SLAB:
    # The eyeballs carry no weight in the source.
    raw[raw.sum(1)==0,cols.index("Bone.003")] = 1
raw /= np.maximum(raw.sum(1,keepdims=True),1e-6)
posed = np.zeros_like(spots)
for j,n in enumerate(cols):
    use = raw[:,j]>0
    posed[use] += raw[use,j:j+1]*((spots[use]-heads[n])@spin[n].T+place[n])
NAMES = list(FROM)
share = np.zeros((len(spots),len(NAMES)),np.float32)
for j,n in enumerate(cols):
    share[:,NAMES.index(roles(n))] += raw[:,j]
rest = {}
for n,r in WHERE.items():
    rest[r] = place[n].copy()
if SLAB:
    hip,top = rest["Hips"],rest["UpperChest"]
    rest["Chest"] = hip*.55+top*.45
    # Split the long lower back between hips and chest by height.
    h,c = NAMES.index("Hips"),NAMES.index("Chest")
    t = np.clip((posed[:,2]-hip[2]-.05)/(top[2]-hip[2]),0,1)*.75
    share[:,c] = share[:,h]*t
    share[:,h] *= 1-t
    for side,s in (("Left",1),("Right",-1)):
        rest[side+"Shoulder"] = rest[side+"UpperArm"]*[.35,1,1]
        rest[side+"Toes"] = rest[side+"Foot"]+np.array([0,-.22,-.05])
else:
    for side in ("Left","Right"):
        s = "L" if side=="Left" else "R"
        rest[side+"Hand"] = place["Bone.002_"+s+".003"]*.5+place["Bone.002_"+s+".007"]*.5
rest = {n:rest[n] for n in NAMES}
order = np.argsort(-share,1)[:,:4]
keep = np.zeros_like(share)
np.put_along_axis(keep,order,np.take_along_axis(share,order,1),1)
share = keep/np.maximum(keep.sum(1,keepdims=True),1e-6)

folder = Path(bpy.app.tempdir)
AXES = {n:np.eye(3) for n in NAMES}


def grab(name, side):
    image = bpy.data.images[name]
    image.scale(side,side)
    px = np.empty(side*side*4,np.float32)
    image.pixels.foreach_get(px)
    return px.reshape(side,side,4)


def picture(name, px, plain=False):
    image = bpy.data.images.new(name,px.shape[1],px.shape[0],alpha=True)
    if plain:
        image.colorspace_settings.name = "Non-Color"
    image.pixels.foreach_set(np.clip(px,0,1).astype(np.float32).ravel())
    image.pack()
    return image


def noise(side, cells, seed):
    dice = np.random.default_rng(seed)
    total = np.zeros((side,side),np.float32)
    for k in range(4):
        n = cells*2**k
        grid = dice.random((n,n))
        at = np.arange(side)*n/side
        i = at.astype(int)
        f = at-i
        f = f*f*(3-2*f)
        a = grid[np.ix_(i,i)]*(1-f)[None]+grid[np.ix_(i,(i+1)%n)]*f[None]
        b = grid[np.ix_((i+1)%n,i)]*(1-f)[None]+grid[np.ix_((i+1)%n,(i+1)%n)]*f[None]
        total += (a*(1-f)[:,None]+b*f[:,None])*.5**(k+1)
    return total


def bumps(height, strength):
    dx = (np.roll(height,-1,1)-np.roll(height,1,1))*strength
    dy = (np.roll(height,-1,0)-np.roll(height,1,0))*strength
    n = np.dstack([-dx,-dy,np.ones_like(dx)])
    n /= np.linalg.norm(n,axis=2,keepdims=True)
    return np.dstack([n*.5+.5,np.ones_like(dx)])


def paint(name, color, bump, rough):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    tree = m.node_tree
    shader = tree.nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = rough
    tex = tree.nodes.new("ShaderNodeTexImage")
    tex.image = color
    tree.links.new(tex.outputs["Color"],shader.inputs["Base Color"])
    if bump:
        tex = tree.nodes.new("ShaderNodeTexImage")
        tex.image = bump
        node = tree.nodes.new("ShaderNodeNormalMap")
        tree.links.new(tex.outputs["Color"],node.inputs["Color"])
        tree.links.new(node.outputs["Normal"],shader.inputs["Normal"])
    m.use_backface_culling = name!="Rag"
    return m


def cured(px, seed):
    """The Crucible's hide: the author's paint turned sallow green, with old scald marks."""
    grey = px[...,:3]@np.array([.3,.59,.11],np.float32)
    grey = grey/np.percentile(grey,90)*.56
    red = np.clip(px[...,0]-px[...,1:3].mean(-1),0,1)
    out = grey[...,None]*np.array([.74,.90,.52])*.78+px[...,:3]*np.array([.62,.74,.50])*.3
    out += red[...,None]*np.array([.10,-.06,-.05])
    burn = np.clip((noise(px.shape[0],7,seed)-.56)*5,0,1)[...,None]
    out = out*(1-burn*.35)+out*np.array([.95,.68,.62])*burn*.35
    return np.dstack([out,np.ones_like(grey)])


if SLAB:
    skin = cured(grab("diffuse",1024)*np.append(np.repeat(.4+.6*grab("ao",1024)[...,:1],3,2)[0,0]*0+1,1),4)
    skin[...,:3] *= .45+.55*grab("ao",1024)[...,:1]
    hide = paint("Hide",picture("slab_hide",skin),picture("slab_bump",bumps(grab("displacement.001",1024)[...,0],7),True),.66)
else:
    hide = paint("Hide",picture("lank_hide",cured(grab("test_None_color.png",1024),9)),picture("lank_bump",grab("test_None_nmap.png",1024),True),.62)
weave = noise(512,6,2)
grime = noise(512,3,5)
cloth = np.dstack([(np.array([.17,.15,.125])*(.55+.9*weave[...,None])*(.6+.7*grime[...,None])),np.ones((512,512))])
if SLAB:
    rag = paint("Rag",picture("work_cloth",cloth),picture("work_cloth_bump",bumps(noise(512,12,8)*.7+np.random.default_rng(1).random((512,512))*.05,5),True),.95)
else:
    rag = paint("Rag",picture("lank_skirt",grab("skirt test_Volume97_color.png",512)*np.array([.7,.68,.62,1])),picture("lank_skirt_bump",grab("skirt test_Volume97_nmap.png",512),True),.93)

scene = bpy.context.scene
rig = bpy.data.objects.new("Horde",bpy.data.armatures.new("Horde"))
scene.collection.objects.link(rig)
for o in bpy.data.objects:
    o.select_set(False)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")
made = {}
for name in NAMES:
    b = made[name] = rig.data.edit_bones.new("b_"+name)
    b.tail = (0,.1,0)
    b.matrix = Matrix.Translation(Vector(rest[name]))
    b.length = .12
    if FROM[name]:
        b.parent = made[FROM[name]]
bpy.ops.object.mode_set(mode="OBJECT")
AXES = {n:np.array(rig.data.bones["b_"+n].matrix_local.to_3x3()) for n in NAMES}


def surface(name, verts, faces, uvs, weights, material):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts.tolist(),[],faces)
    layer = mesh.uv_layers.new(name="UVMap")
    layer.data.foreach_set("uv",np.asarray(uvs,np.float32).ravel())
    mesh.materials.append(material)
    o = bpy.data.objects.new(name,mesh)
    scene.collection.objects.link(o)
    made = [o.vertex_groups.new(name="b_"+n) for n in NAMES]
    for i,row in enumerate(weights):
        for j in np.nonzero(row>.001)[0]:
            made[j].add([i],float(row[j]),"REPLACE")
    for p in mesh.polygons:
        p.use_smooth = True
    return o


uv = np.empty(len(body.data.loops)*2,np.float32)
body.data.uv_layers.active.data.foreach_get("uv",uv)
uv = uv.reshape(-1,2)
faces = [list(p.vertices) for p in body.data.polygons]
loops = [list(p.loop_indices) for p in body.data.polygons]
flat = [i for row in loops for i in row]
parts = [surface("Body",posed,faces,uv[flat],share,hide)]
if SLAB:
    # Trousers: his own surface from the belt to the shin, let out and creased.
    normals = np.array([v.normal for v in parts[0].data.vertices])
    legs = share[:,[NAMES.index(s+p) for s in ("Left","Right") for p in ("UpperLeg","LowerLeg")]].sum(1)
    hem,belt = .22,rest["Hips"][2]+.09
    near = (legs+share[:,NAMES.index("Hips")]>.35)
    inside = near&(posed[:,2]>hem)&(posed[:,2]<belt)
    chosen = [i for i,f in enumerate(faces) if any(inside[v] for v in f) and all(near[v] for v in f)]
    used = sorted({v for i in chosen for v in faces[i]})
    index = {v:i for i,v in enumerate(used)}
    p = posed[used]
    fold = .5+.5*np.sin(p[:,2]*46+np.sin(np.arctan2(p[:,1],p[:,0])*3)*2.2)
    loose = np.clip((belt-p[:,2])/.12,0,1)
    out = p+normals[used]*(.018+loose[:,None]*(.018+.016*fold[:,None]))
    # A clean waistband and clean hems, whatever way his own triangles run.
    out[:,2] = np.clip(out[:,2],hem,belt)
    wrap = lambda v: (np.arctan2(out[v][1],out[v][0]-np.sign(out[v][0])*.2)*.6,out[v][2]*1.6)
    parts.append(surface("Trousers",out,[[index[v] for v in faces[i]] for i in chosen],[wrap(index[v]) for i in chosen for v in faces[i]],share[used],rag))
else:
    skirt = bpy.data.objects[CLOTH]
    sp = fitted(points(skirt))
    close = np.array([np.argmin(((posed-q)**2).sum(1)) for q in sp])
    sway = share[close].copy()
    # Most of the skirt hangs from the hips; each side leans a little with its leg.
    hips = np.eye(len(NAMES))[NAMES.index("Hips")]
    legs = np.zeros_like(sway)
    side = np.clip(sp[:,0]/.16*.5+.5,0,1)
    legs[:,NAMES.index("LeftUpperLeg")] = side
    legs[:,NAMES.index("RightUpperLeg")] = 1-side
    k = np.clip((rest["Hips"][2]-.08-sp[:,2])/.5,0,.8)[:,None]
    sway = hips*(1-k)+legs*k
    suv = np.empty(len(skirt.data.loops)*2,np.float32)
    skirt.data.uv_layers.active.data.foreach_get("uv",suv)
    sf = [list(q.vertices) for q in skirt.data.polygons]
    flat = [i for q in skirt.data.polygons for i in q.loop_indices]
    parts.append(surface("Skirt",sp,sf,suv.reshape(-1,2)[flat],sway,rag))
for o in parts:
    count = sum(len(p.vertices)-2 for p in o.data.polygons)
    limit = 11000 if o is parts[0] else 2600
    if count>limit:
        bpy.context.view_layer.objects.active = o
        m = o.modifiers.new("Fewer","DECIMATE")
        m.ratio = limit/count
        with bpy.context.temp_override(object=o,active_object=o,selected_objects=[o]):
            bpy.ops.object.modifier_apply(modifier=m.name)
for o in bpy.data.objects:
    o.select_set(o in parts)
bpy.context.view_layer.objects.active = parts[0]
bpy.ops.object.join()
body = parts[0]
body.name = body.data.name = "Body"
print("HORDE",KIND,"tris",sum(len(p.vertices)-2 for p in body.data.polygons))
for o in list(bpy.data.objects):
    if o not in (rig,body):
        bpy.data.objects.remove(o)
for a in list(bpy.data.actions):
    bpy.data.actions.remove(a)
body.parent = rig
body.modifiers.new("Rig","ARMATURE").object = rig
spots = np.array([v.co for v in body.data.vertices])
share = np.zeros((len(spots),len(NAMES)),np.float32)
column = {body.vertex_groups["b_"+n].index:i for i,n in enumerate(NAMES)}
for i,v in enumerate(body.data.vertices):
    for g in v.groups:
        share[i,column[g.group]] = g.weight
share /= np.maximum(share.sum(1,keepdims=True),1e-6)


def source(name):
    d = np.load(Path(CLIPS)/("ual_"+name+".npz"))
    return {n:d["spin"][:,i].astype(np.float64) for i,n in enumerate(d["names"])},d["way"].astype(np.float64)


def part(m, k):
    q = Matrix(m.tolist()).to_quaternion()
    return np.array(Matrix.Identity(3).to_quaternion().slerp(q,min(k,1)).to_matrix())


still,stand = source("Idle_Loop")
scene.render.fps = RATE
rig.animation_data_create()
UPPER = lambda n: "Arm" in n or "Hand" in n or "Shoulder" in n or n in ("Head","UpperChest")
for clip,(name,over,pace,arms,loops) in TABLE.items():
    spin,way = source(name)
    above = source(over)[0] if over else spin
    tall = rest["Hips"][2]/stand[0,2]
    count = len(way)
    want = int(np.ceil((count-1)/pace))+1
    keys = {n:[] for n in NAMES}
    places = []
    for f in range(want):
        at = min(count-1,int(round(f*pace)))
        world,spot = {},{}
        for n,up in FROM.items():
            clipped = above if UPPER(n) else spin
            move = clipped[n][min(at,len(clipped[n])-1)]@still[n][0].T
            if "Arm" in n or "Hand" in n or "Shoulder" in n:
                move = part(move,(.52 if SLAB else .8) if clip in ("march","aim","shoot") else arms)
            if SLAB and clip=="run" and "Leg" in n:
                move = part(move,.8)
            world[n] = move
            spot[n] = spot[up]+world[up]@(rest[n]-rest[up]) if up else rest[n]+(way[at]-stand[0])*tall
        height = np.zeros(len(spots))
        for i,n in enumerate(NAMES):
            use = share[:,i]>0
            height[use] += share[use,i]*((spots[use]-rest[n])@world[n].T+spot[n])[:,2]
        lift = -np.percentile(height,.3)
        if clip=="run":
            lift = max(lift,0) if lift>0 else lift*.5
        for n,up in FROM.items():
            now = AXES[n].T@((world[up].T if up else np.eye(3))@world[n])@AXES[n]
            q = np.array(Matrix(now.tolist()).to_quaternion())
            if keys[n] and q@keys[n][-1]<0:
                q = -q
            keys[n].append(q)
        places.append(AXES["Hips"].T@(spot["Hips"]+np.array([0,0,lift])-rest["Hips"]))
    action = bpy.data.actions.new(clip)
    rig.animation_data.action = action
    for n in NAMES:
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
Path(OUT).parent.mkdir(parents=True,exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT,export_format="GLB",export_animation_mode="NLA_TRACKS",export_force_sampling=True,export_image_format="AUTO")
raw = Path(OUT).read_bytes()
size = struct.unpack("<I",raw[12:16])[0]
g = json.loads(raw[20:20+size])
g["asset"]["copyright"] = ("Fatty by Drummyfish, CC0" if SLAB else "Skinny Troll by piacenti, CC-BY 3.0")+"; motions Quaternius UAL1, CC0"
text = json.dumps(g,separators=(",",":")).encode()
text += b" "*(-len(text)%4)
Path(OUT).write_bytes(b"glTF"+struct.pack("<II",2,len(raw)-size+len(text))+struct.pack("<I",len(text))+b"JSON"+text+raw[20+size:])
print("HORDE rest",{n:rest[n].round(2).tolist() for n in NAMES})
