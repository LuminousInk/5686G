"""The finished "Nightmare Hound" by piacenti (CC-BY 3.0, OpenGameArt), given legs that move.

blender -b -P build_hound.py -- final.blend OUT.glb
Body and paint are the author's. The skeleton, its weights and the motions are made here.
"""
import json
from pathlib import Path
import struct
import sys

import bpy
from mathutils import Matrix, Vector
import numpy as np

SOURCE,OUT = sys.argv[sys.argv.index("--")+1:][:2]
LONG,RATE = 1.95,24
bpy.ops.wm.open_mainfile(filepath=SOURCE,load_ui=False,use_scripts=False)
body = bpy.data.objects["hound.002"]
spots = np.array([body.matrix_world@v.co for v in body.data.vertices])
low,high = spots.min(0),spots.max(0)
spots = (spots-(low+high)/2)*2/(high-low).max()
# x stays, forward becomes -y, up becomes z.
spots = np.stack([spots[:,0],-spots[:,2],spots[:,1]],1)*LONG/2
floor = spots[:,2].min()
spots[:,2] -= floor
J = lambda x,f,u: np.array([x,-f,u])*LONG/2-np.array([0,0,floor])
BONES = {"Hips":(None,J(0,-.11,.04)),"Spine":("Hips",J(0,.08,.12)),"Chest":("Spine",J(0,.30,.20)),"Head":("Chest",J(0,.56,.27)),
    "Tail1":("Hips",J(0,-.29,.02)),"Tail2":("Tail1",J(0,-.53,.0)),"Tail3":("Tail2",J(0,-.76,.03))}
END = {"Head":J(0,.98,.30),"Tail3":J(0,-1,.0)}
for side,s in (("Left",1),("Right",-1)):
    BONES.update({side+"ForeUpper":("Chest",J(s*.22,.48,.16)),side+"ForeLower":(side+"ForeUpper",J(s*.29,.40,-.18)),side+"ForeFoot":(side+"ForeLower",J(s*.34,.60,-.44)),
        side+"HindUpper":("Hips",J(s*.16,.05,.0)),side+"HindLower":(side+"HindUpper",J(s*.26,.18,-.28)),side+"HindFoot":(side+"HindLower",J(s*.30,-.03,-.45))})
    END.update({side+"ForeFoot":J(s*.42,.72,-.60),side+"HindFoot":J(s*.42,.12,-.60)})
NAMES = list(BONES)
rest = {n:BONES[n][1] for n in NAMES}
UP = {n:BONES[n][0] for n in NAMES}
NEXT = {"Hips":"Spine","Spine":"Chest","Chest":"Head","Tail1":"Tail2","Tail2":"Tail3"}


def reach(n):
    a = rest[n]
    b = END.get(n)
    if b is None:
        child = NEXT.get(n) or next(c for c in NAMES if UP[c]==n)
        b = rest[child]
    t = np.clip(((spots-a)@(b-a))/((b-a)@(b-a)),0,1)[:,None]
    return np.linalg.norm(spots-(a+t*(b-a)),axis=1)


far = np.stack([reach(n) for n in NAMES],1)
for j,n in enumerate(NAMES):
    # Legs are leaner than the barrel they hang from, and own nothing across the middle.
    if "Fore" in n or "Hind" in n:
        s = 1 if n.startswith("Left") else -1
        far[:,j] += np.clip(.10-spots[:,0]*s,0,1)*4
    elif n in ("Hips","Spine","Chest"):
        far[:,j] = np.maximum(far[:,j]-.10,.004)+np.clip(.36-spots[:,2],0,1)*.8
share = 1/np.maximum(far,.01)**5
share /= share.sum(1,keepdims=True)
edges = np.array([e.vertices[:] for e in body.data.edges])
count = np.bincount(edges.ravel(),minlength=len(spots))[:,None]
for _ in range(5):
    total = np.zeros_like(share)
    np.add.at(total,edges[:,0],share[edges[:,1]])
    np.add.at(total,edges[:,1],share[edges[:,0]])
    share = share*.5+total/np.maximum(count,1)*.5
order = np.argsort(-share,1)[:,:4]
keep = np.zeros_like(share)
np.put_along_axis(keep,order,np.take_along_axis(share,order,1),1)
share = keep/keep.sum(1,keepdims=True)


def shrink(name, side, tint=None, plain=False):
    image = bpy.data.images[name]
    image.scale(side,side)
    px = np.empty(side*side*4,np.float32)
    image.pixels.foreach_get(px)
    px = px.reshape(-1,4)
    if tint:
        grey = px[:,:3]@np.array([.3,.59,.11],np.float32)
        px[:,:3] = (px[:,:3]*.62+grey[:,None]*.38)*np.array(tint)
    px[:,3] = 1
    made = bpy.data.images.new(name.split(".")[0].replace(" ","_")+"_small",side,side)
    if plain:
        made.colorspace_settings.name = "Non-Color"
    made.pixels.foreach_set(np.clip(px,0,1).astype(np.float32).ravel())
    made.pack()
    return made


material = bpy.data.materials.new("Hide")
material.use_nodes = True
tree = material.node_tree
shader = tree.nodes["Principled BSDF"]
shader.inputs["Roughness"].default_value = .58
color = tree.nodes.new("ShaderNodeTexImage")
color.image = shrink("final color",1024,(1.0,.98,.86))
tree.links.new(color.outputs["Color"],shader.inputs["Base Color"])
bump = tree.nodes.new("ShaderNodeTexImage")
bump.image = shrink("retopo high_defaultMat_nmap.png",1024,None,True)
node = tree.nodes.new("ShaderNodeNormalMap")
tree.links.new(bump.outputs["Color"],node.inputs["Color"])
tree.links.new(node.outputs["Normal"],shader.inputs["Normal"])
material.use_backface_culling = True

mesh = bpy.data.meshes.new("Body")
mesh.from_pydata(spots.tolist(),[],[list(p.vertices) for p in body.data.polygons])
uv = np.empty(len(body.data.loops)*2,np.float32)
body.data.uv_layers.active.data.foreach_get("uv",uv)
flat = [i for p in body.data.polygons for i in p.loop_indices]
mesh.uv_layers.new(name="UVMap").data.foreach_set("uv",uv.reshape(-1,2)[flat].ravel())
mesh.materials.append(material)
for p in mesh.polygons:
    p.use_smooth = True
scene = bpy.context.scene
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
hound = bpy.data.objects.new("Body",mesh)
rig = bpy.data.objects.new("Hound",bpy.data.armatures.new("Hound"))
scene.collection.objects.link(hound)
scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")
made = {}
for n in NAMES:
    b = made[n] = rig.data.edit_bones.new("b_"+n)
    b.tail = (0,.1,0)
    b.matrix = Matrix.Translation(Vector(rest[n]))
    b.length = .1
    if UP[n]:
        b.parent = made[UP[n]]
bpy.ops.object.mode_set(mode="OBJECT")
AXES = {n:np.array(rig.data.bones["b_"+n].matrix_local.to_3x3()) for n in NAMES}
groups = [hound.vertex_groups.new(name="b_"+n) for n in NAMES]
for i,row in enumerate(share):
    for j in np.nonzero(row>.004)[0]:
        groups[j].add([i],float(row[j]),"REPLACE")
hound.parent = rig
hound.modifiers.new("Rig","ARMATURE").object = rig
# Whatever the joints are named, a prop on the body looks for these.
WAVE = lambda t,o=0: np.sin(2*np.pi*(t+o))
SMOOTH = lambda t: t*t*(3-2*t)


def gait(t, swing, fold, flex, spread):
    """One stride. Positive pitch carries a foot back."""
    pose = {"Hips":flex*WAVE(t,.1),"Spine":-flex*1.2*WAVE(t,.1),"Chest":-flex*.7*WAVE(t,.1),"Head":flex*.8*WAVE(t,.05),"Tail1":flex*WAVE(t,.4)+6,"Tail2":flex*WAVE(t,.3),"Tail3":flex*WAVE(t,.2)}
    for side,s in (("Left",0),("Right",spread)):
        for pair,o in (("Fore",.5),("Hind",0)):
            at = t+o+s
            pose[side+pair+"Upper"] = swing*WAVE(at)
            lift = max(0,np.cos(2*np.pi*at)*-1)
            pose[side+pair+"Lower"] = (1 if pair=="Fore" else -1)*fold*lift*(1 if pair=="Fore" else .8)
            pose[side+pair+"Foot"] = fold*.6*lift*(1 if pair=="Fore" else 1.1)
    return pose


def idle(t):
    return {"Head":3*WAVE(t),"Chest":1.2*WAVE(t,.1),"Tail1":(0,0,8*WAVE(t)),"Tail2":(0,0,10*WAVE(t,-.15)),"Tail3":(0,0,12*WAVE(t,-.3)),
        **{s+"ForeUpper":-1.2*WAVE(t,.1) for s in ("Left","Right")}}


def bite(t, turn=0):
    back = SMOOTH(min(1,t/.35))*(1-SMOOTH(np.clip((t-.35)/.15,0,1)))
    out = SMOOTH(np.clip((t-.35)/.15,0,1))*(1-SMOOTH(np.clip((t-.6)/.4,0,1)))
    pose = {"Chest":(14*back-16*out,0,turn*(out-back*.6)),"Head":(-22*back+26*out,0,turn*.8*(out-back)),"Spine":(6*back-8*out,0,0),"Tail1":20*out,"Tail2":10*out}
    for s in ("Left","Right"):
        pose[s+"ForeUpper"] = 18*back-34*out
        pose[s+"ForeLower"] = 20*out
        pose[s+"HindUpper"] = -14*back+24*out
        pose[s+"HindLower"] = 10*back
    return pose


def pain(t):
    k = SMOOTH(min(1,t/.2))*(1-SMOOTH(np.clip((t-.3)/.7,0,1)))
    return {"Chest":(10*k,0,14*k),"Head":(-16*k,0,26*k),"Hips":(-6*k,0,-8*k),"LeftForeLower":26*k,"LeftForeUpper":-14*k,"Tail1":24*k}


def die(t):
    k = SMOOTH(min(1,t/.62))
    late = SMOOTH(np.clip((t-.35)/.65,0,1))
    pose = {"Hips":(0,86*k,10*k),"Head":(10*late,-14*late,-16*k),"Tail1":(-10*late,0,18*late),"Tail2":(0,0,16*late)}
    for s,o in (("Left",1),("Right",.6)):
        pose[s+"ForeUpper"] = -30*k*o+12*late
        pose[s+"ForeLower"] = 40*late*o
        pose[s+"HindUpper"] = 22*k*o
        pose[s+"HindLower"] = -30*late
    return pose


CLIPS = {"stand-loop":(48,idle),"walk-loop":(24,lambda t:gait(t,20,30,3,.5)),"run-loop":(14,lambda t:gait(t,40,54,11,.13)),
    "attack":(26,lambda t:bite(t,10)),"attack2":(26,lambda t:bite(t,-16)),"pain":(14,pain),"die":(26,die)}
scene.render.fps = RATE
rig.animation_data_create()
for clip,(frames,pose_at) in CLIPS.items():
    action = bpy.data.actions.new(clip)
    rig.animation_data.action = action
    last = {}
    for f in range(frames+1):
        pose = pose_at(f/frames)
        world,spot = {},{}
        for n in NAMES:
            turn = pose.get(n,0)
            turn = turn if isinstance(turn,tuple) else (turn,0,0)
            local = np.array((Matrix.Rotation(np.radians(turn[2]),3,"Z")@Matrix.Rotation(np.radians(turn[1]),3,"Y")@Matrix.Rotation(np.radians(turn[0]),3,"X")))
            up = UP[n]
            world[n] = world[up]@local if up else local
            spot[n] = spot[up]+world[up]@(rest[n]-rest[up]) if up else rest[n].copy()
            now = AXES[n].T@local@AXES[n]
            q = np.array(Matrix(now.tolist()).to_quaternion())
            if n in last and q@last[n]<0:
                q = -q
            last[n] = q
            bone = rig.pose.bones["b_"+n]
            bone.rotation_mode = "QUATERNION"
            bone.rotation_quaternion = q
            bone.keyframe_insert("rotation_quaternion",frame=f)
        height = np.zeros(len(spots))
        for j,n in enumerate(NAMES):
            use = share[:,j]>0
            height[use] += share[use,j]*((spots[use]-rest[n])@world[n].T+spot[n])[:,2]
        lift = -np.percentile(height,.4)
        if clip=="run-loop":
            lift = lift+.05*max(0,WAVE(f/frames,.3))
        bone = rig.pose.bones["b_Hips"]
        bone.location = AXES["Hips"].T@np.array([0,0,lift])
        bone.keyframe_insert("location",frame=f)
    slot = rig.animation_data.action_slot
    rig.animation_data.action = None
    track = rig.animation_data.nla_tracks.new()
    track.name = clip
    strip = track.strips.new(clip,0,action)
    if strip.action_slot is None:
        strip.action_slot = slot
    track.mute = True
Path(OUT).parent.mkdir(parents=True,exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT,export_format="GLB",export_animation_mode="NLA_TRACKS",export_force_sampling=True,export_image_format="JPEG",export_image_quality=88)
raw = Path(OUT).read_bytes()
size = struct.unpack("<I",raw[12:16])[0]
g = json.loads(raw[20:20+size])
g["asset"]["copyright"] = "Nightmare Hound by piacenti, CC-BY 3.0; rig and motions made for this game"
text = json.dumps(g,separators=(",",":")).encode()
text += b" "*(-len(text)%4)
Path(OUT).write_bytes(b"glTF"+struct.pack("<II",2,len(raw)-size+len(text))+struct.pack("<I",len(text))+b"JSON"+text+raw[20+size:])
print("HOUND tris",sum(len(p.vertices)-2 for p in mesh.polygons),"tall",round(spots[:,2].max(),2))
