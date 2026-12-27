"""Materials, skinning, posed clips and export for build_raider.py."""
import json
import math

import bpy
import bmesh
from mathutils import Euler, Matrix, Quaternion, Vector

from resize_gltf import resize
from worn_paint import finish_atlas, material

SIDES = (("l","Left"),("r","Right"))
NAMES = {"pelvis":"Hips","spine_01":"Spine","spine_02":"Chest","spine_03":"UpperChest","neck_01":"Neck","head":"Head"}
for low,high in SIDES:
    NAMES.update({"clavicle_"+low:high+"Shoulder","upperarm_"+low:high+"UpperArm","lowerarm_"+low:high+"LowerArm","hand_"+low:high+"Hand",
        "thigh_"+low:high+"UpperLeg","calf_"+low:high+"LowerLeg","foot_"+low:high+"Foot","ball_"+low:high+"Toes"})
    for finger,title in (("index","Index"),("middle","Middle"),("ring","Ring"),("pinky","Little"),("thumb","Thumb")):
        joints = ("Metacarpal","Proximal","Distal") if finger=="thumb" else ("Proximal","Intermediate","Distal")
        for i,joint in enumerate(joints):
            NAMES["%s_0%d_%s" % (finger,i+1,low)] = high+title+joint
FPS = 30


WHO = "raider"


def paints(asset):
    table = clothes(asset)
    mask = (asset("middleage_lightskinned_male_diffuse.png"),None,0.0)
    sweater = (asset("shirt-knit.png"),asset("shirt-knit-NORM.png"),.72)
    jeans = (asset("cargo_pants_diff.png"),asset("cargo_pants_norm.png"),.12)
    if WHO=="ghoul":
        # Cooked skin: raw meat shows where the surface has split.
        table["Skin"] = material("Rot",(.205,.120,.075),.54,0,1.0,bare=(.115,.018,.012),bare_metal=0,rust=1.45,image=mask,grain=1.6,mud=.7,grime=.4,folds=.35)
        table["Shirt"] = material("Rag",(.060,.050,.038),.95,0,.8,bare=(.16,.13,.09),bare_metal=0,image=sweater,grain=.4,mud=1.0,grime=.45,folds=.6)
        table["Vest"] = material("Scraps",(.030,.024,.020),.8,0,1.0,bare=(.10,.06,.035),bare_metal=0,grain=.7,mud=.5,grime=.45,folds=.5)
        table["Pants"] = material("Denim",(.070,.095,.135),.95,0,.8,bare=(.13,.13,.12),bare_metal=0,image=jeans,grain=.4,mud=1.1,grime=.45)
        table["Eye"] = material("Eye",(.33,.30,.20),.15,0,grain=0)
    if WHO in ("ticket","dealer"):
        old = WHO=="ticket"
        table["Skin"] = material("Face",(.86,.70,.60) if old else (.62,.60,.58),.55,0,image=(asset("old_lightskinned_male_diffuse.png" if old else "middleage_darkskinned_male_diffuse.png"),None,0.0),grain=.10,grime=.5)
        table["Eye"] = material("Iris",(.95,.93,.90),.12,0,image=(asset("grey_eye.png" if old else "brown_eye.png"),None,0.0),grain=0)
        table["Hair"] = material("Hair",(.30,.235,.165) if old else (.050,.042,.036),.8,0,grain=.1)
    if WHO=="ticket":
        table["Cloth"] = material("Kerchief",(.150,.030,.020),.9,0,.6,bare=(.22,.09,.05),bare_metal=0,grain=.6,mud=.3,grime=.45)
        table["Shirt"] = material("Work",(.040,.060,.095),.92,0,.5,bare=(.10,.105,.11),bare_metal=0,image=sweater,grain=.3,mud=.3,grime=.45,folds=.5)
        table["Pants"] = material("Duck",(.42,.27,.15),.92,0,.8,bare=(.17,.125,.08),bare_metal=0,image=jeans,grain=.3,mud=.6,grime=.5)
        table["Hat"] = material("Cap",(.036,.052,.080),.9,0,.6,bare=(.10,.105,.11),bare_metal=0,grain=.9,mud=.2,grime=.4)
        table["Vest"] = material("Hide",(.095,.045,.020),.62,0,1.0,bare=(.19,.11,.055),bare_metal=0,grain=.7,mud=.5,grime=.45)
    elif WHO=="dealer":
        table["Shirt"] = material("Linen",(.22,.195,.145),.92,0,.5,bare=(.26,.22,.16),bare_metal=0,image=sweater,grain=.3,mud=.4,grime=.45,folds=.5)
        table["Pants"] = material("Black",(.13,.115,.105),.92,0,.8,bare=(.09,.075,.06),bare_metal=0,image=jeans,grain=.3,mud=.6,grime=.5)
        table["Hat"] = material("Felt",(.030,.022,.017),.9,0,.6,bare=(.085,.06,.04),bare_metal=0,grain=.9,mud=.35,grime=.4)
        table["Vest"] = material("Brocade",(.062,.034,.030),.6,0,1.0,bare=(.12,.075,.055),bare_metal=0,grain=.7,mud=.25,grime=.45)
        table["Cloth"] = material("Silk",(.175,.036,.020),.8,0,.8,bare=(.22,.09,.05),bare_metal=0,grain=.6,mud=.3,grime=.45)
    return table


def clothes(asset):
    sweater = (asset("shirt-knit.png"),asset("shirt-knit-NORM.png"),.72)
    pants = (asset("cargo_pants_diff.png"),asset("cargo_pants_norm.png"),.12)
    return {
        # Hard desert sun lifts every tone, so the paint sits dark and the hues sit apart.
        "Skin":material("Skin",(.50,.30,.20),.55,0,image=(asset("middleage_lightskinned_male_diffuse.png"),None,0.0),grain=.18,mud=.8,grime=.4),
        "Shirt":material("Shirt",(.165,.030,.019),.92,0,.5,bare=(.16,.055,.035),bare_metal=0,image=sweater,grain=.3,mud=.45,grime=.4,folds=.5),
        "Pants":material("Pants",(.40,.40,.37),.92,0,.8,bare=(.10,.095,.08),bare_metal=0,image=pants,grain=.3,mud=.8,grime=.55),
        "Boots":material("Boots",(.10,.066,.044),.58,0,.9,bare=(.11,.065,.036),bare_metal=0,image=(asset("boot.png"),None,.3),grain=.4,mud=.5,grime=.5),
        "Sack":material("Sack",(.170,.122,.070),.95,0,.6,bare=(.24,.18,.11),bare_metal=0,grain=.9,mud=1.2,grime=.4),
        "Leather":material("Strap",(.030,.017,.010),.55,0,1.0,bare=(.12,.065,.032),bare_metal=0,grain=.5,mud=.4,grime=.45),
        "Cloth":material("Cloth",(.155,.135,.100),.95,0,.8,bare=(.24,.20,.14),bare_metal=0,grain=.9,mud=.9,grime=.4),
        "Scrap":material("Scrap",(.235,.125,.016),.6,0,1.0,bare=(.17,.15,.13),bare_metal=.85,rust=1.5,grain=.45,grime=.45),
        "Steel":material("Pipe",(.085,.080,.075),.45,1,.8,bare=(.33,.31,.29),rust=.85,grain=.35,grime=.45),
        "Rubber":material("Tyre",(.014,.013,.013),.82,0,.6,bare=(.045,.042,.038),bare_metal=0,grain=.5,mud=.4,grime=.5),
        "Wood":material("Wood",(.120,.050,.020),.55,0,1.0,bare=(.22,.13,.07),bare_metal=0,grain=.4,grime=.45),
        "Glass":material("Glass",(.012,.014,.012),.12,0,grain=0),
        "Tape":material("Tape",(.17,.16,.135),.7,0,.6,bare=(.08,.065,.045),bare_metal=0,grain=.4,grime=.45)
    }


def paint_for(name):
    for start,title in (("Skin","Skin"),("Shirt","Shirt"),("Pants","Pants"),("Boots","Boots"),("Mask","Sack"),("Cord","Cloth"),("Wrap","Cloth"),("Scarf","Cloth"),("Eyes","Eye"),("Hair","Hair"),("Hat","Hat"),("Apron","Vest"),("Vest","Vest"),
            ("GoggleBand","Leather"),("Goggle","Steel"),("Lens","Glass"),("Plate","Scrap"),("Rear","Scrap"),("Knee","Scrap"),("Tyre","Rubber"),
            ("Tape","Tape"),("Stock","Wood"),("Foregrip","Wood"),("Handle","Wood"),("Butt","Rubber")):
        if name.startswith(start):
            return title
    if name.startswith(("Brace","Belt","Pouch","Flap")):
        return "Leather"
    return "Steel"


# Rigid parts follow one bone. Loose parts copy the nearest body weights.
def skinning(parts, rigid, rig):
    source = parts["Shirt"]
    for name,ob in parts.items():
        bone = rigid.get(name)
        if bone:
            ob.vertex_groups.clear()
            ob.vertex_groups.new(name="hand_r" if bone=="Gun" else bone).add(range(len(ob.data.vertices)),1,"REPLACE")
        elif not ob.vertex_groups:
            mod = ob.modifiers.new("Copy","DATA_TRANSFER")
            mod.object = source
            mod.use_vert_data = True
            mod.data_types_verts = {"VGROUP_WEIGHTS"}
            mod.vert_mapping = "POLYINTERP_NEAREST"
            for group in source.vertex_groups:
                ob.vertex_groups.new(name=group.name)
            bpy.context.view_layer.update()
            mesh = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()),preserve_all_data_layers=True,depsgraph=bpy.context.evaluated_depsgraph_get())
            ob.modifiers.clear()
            ob.data = mesh


def join(scene, parts, paint):
    for name,ob in parts.items():
        while len(ob.data.uv_layers)>1:
            ob.data.uv_layers.remove(ob.data.uv_layers[-1])
        if ob.data.uv_layers:
            ob.data.uv_layers[0].name = "Source"
        else:
            ob.data.uv_layers.new(name="Source")
        ob.data.materials.clear()
        ob.data.materials.append(paint[paint_for(name)])
        for face in ob.data.polygons:
            face.material_index = 0
    bpy.ops.object.select_all(action="DESELECT")
    for ob in parts.values():
        ob.select_set(True)
    bpy.context.view_layer.objects.active = parts["Skin"]
    bpy.ops.object.join()
    whole = parts["Skin"]
    whole.name = whole.data.name = "Raider"
    whole.data.uv_layers.new(name="UVMap")
    whole.data.uv_layers.active = whole.data.uv_layers["UVMap"]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.quads_convert_to_tris()
    bpy.ops.uv.smart_project(angle_limit=math.radians(66),island_margin=0)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(rotate=True,scale=True,margin_method="FRACTION",margin=.0012)
    bpy.ops.object.mode_set(mode="OBJECT")
    return whole


# A hand's own frame at rest: thumb side, fingers, palm.
def hand_frame(bones, side):
    wrist = bones["hand_"+side][0]
    along = (bones["middle_01_"+side][0]-wrist).normalized()
    across = (bones["index_01_"+side][0]-bones["pinky_01_"+side][0])
    across = (across-along*across.dot(along)).normalized()
    palm = along.cross(across) if side=="l" else across.cross(along)
    return Matrix((across,along,palm)).transposed()


class Poser:
    def __init__(self, scene, rig, bones):
        self.scene,self.rig,self.bones = scene,rig,bones
        self.rest = {b.name:b.matrix_local.copy() for b in rig.data.bones}
        self.aims = {}
        for side,_ in SIDES:
            self.chain("lowerarm_"+side,"Hand"+side,"Elbow"+side)
            self.chain("calf_"+side,"Foot"+side,"Knee"+side)
        self.frames = {s:hand_frame(bones,s) for s in "lr"}
        for bone in rig.pose.bones:
            bone.rotation_mode = "QUATERNION"

    def empty(self, name):
        ob = bpy.data.objects.new(name,None)
        self.scene.collection.objects.link(ob)
        self.aims[name] = ob
        return ob

    def chain(self, bone, target, pole):
        ik = self.rig.pose.bones[bone].constraints.new("IK")
        ik.target,ik.pole_target,ik.chain_count = self.empty(target),self.empty(pole),2
        ik.use_stretch = False
        ik.pole_angle = 0
        self.fit_pole(bone,ik)

    # Find the pole angle that keeps the rest bend, whatever the bone roll.
    def fit_pole(self, bone, ik):
        lower = self.rig.data.bones[bone]
        upper = lower.parent
        a,b,c = upper.head_local,lower.head_local,lower.tail_local
        bend = (b-(a+c)/2)
        if bend.length<.004 or "calf" in bone:
            bend = Vector((0,-1,0)) if "calf" in bone else Vector((0,1,0))
        bend -= (c-a).normalized()*bend.dot((c-a).normalized())
        ik.target.location = c
        ik.pole_target.location = b+bend.normalized()*.6
        best = None
        for step in range(72):
            ik.pole_angle = math.radians(step*5-180)
            bpy.context.view_layer.update()
            off = (self.rig.pose.bones[bone].head-b).length+sum(abs(x) for r in (self.rig.pose.bones[bone].matrix.to_3x3()-self.rest[bone].to_3x3()) for x in r)*.05
            if best is None or off<best[0]:
                best = (off,ik.pole_angle)
        ik.pole_angle = best[1]
        print("POLE",bone,round(best[0],4))

    # Turn a bone about model axes, on top of its rest pose.
    def turn(self, name, euler):
        rest = self.rest[name].to_quaternion()
        spin = Euler([math.radians(a) for a in euler]).to_quaternion()
        self.rig.pose.bones[name].rotation_quaternion = rest.inverted()@spin@rest

    def curl(self, side, angles, thumb):
        across = self.frames[side].col[0]
        way = -1 if side=="l" else 1
        for finger in ("index","middle","ring","pinky"):
            for i in range(3):
                name = "%s_0%d_%s" % (finger,i+1,side)
                angle = angles[0 if finger=="index" else 1][i]
                rest = self.rest[name].to_quaternion()
                spin = Quaternion(across,math.radians(angle*way))
                self.rig.pose.bones[name].rotation_quaternion = rest.inverted()@spin@rest
        for i in range(3):
            name = "thumb_0%d_%s" % (i+1,side)
            rest = self.rest[name].to_quaternion()
            spin = Quaternion(self.frames[side].col[1],math.radians(thumb[i]*way))
            self.rig.pose.bones[name].rotation_quaternion = rest.inverted()@spin@rest

    # Place both hands on the rifle.
    def hold(self, gun, elbows, left=None, free=None):
        spots = {"r":(Vector((-.030,.092,.004)),Vector((.10,-.90,-.42)),Vector((1,0,0))),
                 "l":left or (Vector((.058,-.285,-.010)),Vector((-.62,-.76,.16)),Vector((-.30,0,1)))}
        if free:
            gun,spots = Matrix(),{s:tuple(Vector(v) for v in free[s]) for s in "lr"}
        for side,(at,fingers,palm) in spots.items():
            along = (gun.to_3x3()@fingers).normalized()
            face = gun.to_3x3()@palm
            face = (face-along*face.dot(along)).normalized()
            thumb = face.cross(along) if side=="l" else along.cross(face)
            frame = Matrix((thumb,along,face)).transposed()
            swing = (frame@self.frames[side].inverted()).to_quaternion()
            wrist = gun@at
            self.aims["Hand"+side].location = wrist
            self.aims["Elbow"+side].location = elbows[side]
            self.hands[side] = (swing@self.rest["hand_"+side].to_quaternion()).to_matrix().to_4x4()

    def pose(self, spec):
        self.hands = {}
        hips = self.rig.pose.bones["pelvis"]
        self.turn("pelvis",spec["hips"][1])
        hips.location = self.rest["pelvis"].to_3x3().inverted()@Vector(spec["hips"][0])
        for name in ("spine_01","spine_02","spine_03","neck_01","head","clavicle_l","clavicle_r"):
            self.turn(name,spec.get(name,(0,0,0)))
        for side in "lr":
            at,pitch,toe = spec["foot_"+side]
            self.aims["Foot"+side].location = at
            self.aims["Knee"+side].location = Vector(at)+Vector((.10*(1 if side=="l" else -1),-1.2,.45))
        self.hold(spec.get("gun"),spec["elbows"],spec.get("left"),spec.get("free"))
        bpy.context.view_layer.update()
        for side in "lr":
            _,pitch,toe = spec["foot_"+side]
            for name,want in (("hand_"+side,self.hands[side]),("foot_"+side,Euler((math.radians(pitch),0,math.radians(toe))).to_matrix().to_4x4()@self.rest["foot_"+side].to_3x3().to_4x4())):
                bone = self.rig.pose.bones[name]
                place = want.copy()
                place.translation = bone.head
                bone.matrix = place
                bpy.context.view_layer.update()
            self.turn("ball_"+side,(spec.get("ball_"+side,0),0,0))
        if "free" in spec:
            bend = spec.get("curl",(16,24,14))
            for side in "lr":
                self.curl(side,(bend,tuple(a*1.2 for a in bend)),(8,10,8))
        else:
            self.curl("r",((18,52,30),(58,72,44)),(24,16,14))
            self.curl("l",((44,58,34),(50,62,38)),(10,18,14))
        bpy.context.view_layer.update()

    # Read the solved pose back as plain bone channels.
    def record(self):
        out = {}
        for bone in self.rig.pose.bones:
            parent = bone.parent
            local = (parent.matrix.inverted()@bone.matrix) if parent else bone.matrix.copy()
            home = (self.rest[parent.name].inverted()@self.rest[bone.name]) if parent else self.rest[bone.name]
            delta = home.inverted()@local
            out[bone.name] = (delta.to_translation(),delta.to_quaternion())
        return out


def aimed(at, pitch, yaw, roll=0):
    return Matrix.Translation(at)@Euler((math.radians(pitch),math.radians(roll),math.radians(yaw)),"XYZ").to_matrix().to_4x4()


def smooth(a, b, x):
    t = min(1,max(0,(x-a)/(b-a)))
    return t*t*(3-2*t)


def clips(bones):
    ankle = bones["foot_l"][0].z
    hips = bones["pelvis"][0]
    chest = hips.z+.36
    wave = lambda t,cycles=1,shift=0: math.sin(math.tau*(t*cycles+shift))

    def idle(t):
        sway,breath = wave(t),wave(t,2,.1)
        gun = aimed((-.085,-.235+.004*breath,chest-.085+.006*breath),-27+1.2*sway,30+2*sway,-12)
        return {"hips":((.012+.010*sway,.005,-.034+.003*breath),(3,2.0*sway,-14)),"spine_01":(3,-1.0*sway,2),"spine_02":(2+.8*breath,0,3),"spine_03":(3+1.0*breath,0,4),
            "neck_01":(-3,0,4+5*wave(t,1,.2)),"head":(-3+1.2*wave(t,2,.4),2,4+9*wave(t,1,.2)),
            "foot_l":(Vector((.125,-.115,ankle)),0,10),"foot_r":(Vector((-.150,.125,ankle)),0,-34),
            "gun":gun,"elbows":{"r":Vector((-.62,.42,chest-.35)),"l":Vector((.62,.10,chest-.48))}}

    def run(t):
        stride = 1.02
        def foot(phase):
            p = phase%1
            if p<.36:
                u = p/.36
                return Vector((0,-stride*.36+stride*.72*u,ankle)),(-14*(1-smooth(0,.25,u))+0)+34*smooth(.62,1,u),-26*smooth(.62,1,u)
            u = (p-.36)/.64
            y = stride*.36-stride*.72*(smooth(.05,1,u)*.85+u*.15)
            lift = .27*math.sin(math.pi*min(1,u*1.18))**1.2*(1-.35*u) if u<.85 else .27*math.sin(math.pi*min(1,u*1.18))**1.2*.7
            return Vector((0,y,ankle+max(0,lift)+.05*(1-u)*smooth(0,.15,u))),62*(1-smooth(.10,.62,u))*smooth(-.4,.1,u)-14*smooth(.7,1,u),0
        l,lp,lb = foot(t)
        rr,rp,rb = foot(t+.5)
        l.x,rr.x = .075,-.075
        bob = -math.cos(math.tau*2*(t-.18))
        twist = wave(t,1,.20)
        gun = aimed((-.075+.022*twist,-.255+.012*bob,chest-.02+.022*wave(t,2,.42)),-10+3*bob,52+5*twist,-28)
        return {"hips":((.012*twist,-.02,-.050+.030*bob),(11,2.5*twist,9*twist)),"spine_01":(4,-1.5*twist,-5*twist),"spine_02":(3,-1*twist,-6*twist),"spine_03":(3,0,-5*twist),
            "neck_01":(-8,0,3*twist),"head":(-9+1.5*bob,0,4*twist),
            "foot_l":(l,lp,4),"foot_r":(rr,rp,-4),"ball_l":lb,"ball_r":rb,
            "gun":gun,"elbows":{"r":Vector((-.70,.42,chest-.22)),"l":Vector((.66,.12,chest-.42))}}

    def attack(t):
        up = smooth(0,.24,t)
        since = max(0,t*1.2-.40)
        kick = math.exp(-since*11)*min(1,since/.018) if since>0 else 0
        hold = wave(t,2)*.0015
        low,high = idle(0)["gun"],aimed((-.128,-.365+.055*kick,chest+.175+hold+.012*kick),1.0+5.5*kick,3.0,0)
        gun = low.lerp(high,up)
        lean = up
        return {"hips":((.0,-.035*lean+.015*kick,-.055-.02*lean),(5*lean+3*(1-lean),0,-14-24*lean)),"spine_01":(4,0,2+2*lean),"spine_02":(4-3*kick,0,3+3*lean),"spine_03":(4-4*kick,0,4+3*lean),
            "neck_01":(4*lean,-6*lean,4+10*lean),"head":(10*lean-3,-15*lean,4+13*lean),"clavicle_r":(0,10*lean,0),
            "foot_l":(Vector((.135,-.215,ankle)),0,4),"foot_r":(Vector((-.150,.215,ankle)),0,-46),
            "gun":gun,"elbows":{"r":Vector((-.72,.25,chest-.10)).lerp(Vector((-.74,.12,chest-.18)),lean),"l":Vector((.40,-.10,chest-.60))}}

    def stagger(t):
        hit = smooth(0,.18,t)*(1-smooth(.35,1,t))
        base = idle(0)
        base["hips"] = ((.012,.09*hit,-.034-.05*hit),(3-13*hit,0,-14-12*hit))
        base["spine_02"] = (2-14*hit,0,3-8*hit)
        base["spine_03"] = (3-16*hit,6*hit,4-10*hit)
        base["head"] = (-3+18*hit,8*hit,4)
        base["foot_r"] = (Vector((-.150,.125+.13*hit,ankle+.03*math.sin(math.pi*min(1,t*2)))),0,-34)
        base["gun"] = aimed((-.085,-.235+.07*hit,chest-.085+.05*hit),-27+30*hit,30+16*hit,-12)
        return base
    if WHO in ("ticket","dealer"):
        return {"idle":(standing(ankle,hips,chest,wave),150)}
    if WHO=="ghoul":
        return feral(ankle,hips,chest,wave,run)
    # Frame counts include the closing frame; the run covers its own stride at 3.1 m/s.
    return {"idle":(idle,120),"run":(run,20),"attack":(attack,36),"stagger":(stagger,14)}


def standing(ankle, hips, chest, wave):
    def idle(t):
        sway,breath = wave(t),wave(t,3,.1)
        spec = {"hips":((.014*sway,.0,-.012),(1,1.6*sway,-4)),"spine_01":(2,-.8*sway,1),"spine_02":(1+.7*breath,0,1),"spine_03":(2+.9*breath,0,2),
            "neck_01":(0,0,3*wave(t,1,.2)),"head":(-5+1.5*wave(t,2,.4),1.5*sway,6*wave(t,1,.15)),
            "foot_l":(Vector((.125,-.050,ankle)),0,12),"foot_r":(Vector((-.135,.045,ankle)),0,-20)}
        z = .004*breath
        if WHO=="ticket":
            spec["free"] = {"r":((-.232+.012*sway,-.045,hips.z+.075+z),(.60,-.52,-.60),(1,.35,.25)),"l":((.275+.012*sway,-.05,hips.z-.085+z),(-.05,-.16,-1),(-1,-.15,0))}
            spec["elbows"] = {"r":Vector((-.95,.35,chest-.12)),"l":Vector((.65,.65,chest-.15))}
        else:
            spec["free"] = {"r":((-.105+.010*sway,-.235,hips.z+.105+z),(.90,-.18,-.28),(.12,1,0)),"l":((.095+.010*sway,-.262,hips.z+.085+z),(-.90,-.12,-.22),(-.12,1,0))}
            spec["elbows"] = {"r":Vector((-.70,.35,chest-.32)),"l":Vector((.70,.35,chest-.32))}
        return spec
    return idle


# Hunched and unarmed: it leads with the head and swings at whatever is close.
def feral(ankle, hips, chest, wave, run):
    down = {"r":Vector((-.60,.70,chest-.10)),"l":Vector((.60,.70,chest-.10))}

    def idle(t):
        sway,breath,twitch = wave(t),wave(t,4,.1),max(0,wave(t,3,.3))**9
        return {"hips":((.022*sway,.02,-.075+.005*breath),(12,3*sway,-9)),"spine_01":(12,-2*sway,2),"spine_02":(12+1.5*breath,0,3),"spine_03":(11+1.5*breath,3,5),
            "neck_01":(-8,8,4),"head":(-22+4*twitch,10-9*twitch,4+7*wave(t,1,.2)+16*twitch),
            "foot_l":(Vector((.145,-.13,ankle)),0,16),"foot_r":(Vector((-.150,.12,ankle)),0,-30),"curl":(30,42,24),
            "free":{"r":((-.27+.02*sway,-.36+.012*breath,hips.z-.06+.03*twitch),(.10,-.35,-1),(1,-.2,0)),"l":((.25+.02*sway,-.30,hips.z-.13),(-.05,-.22,-1),(-1,-.2,0))},"elbows":down}

    def rush(t):
        spec = run(t)
        spec.pop("gun")
        reach = wave(t,1,.20)
        spec["hips"] = (spec["hips"][0],(24,3*reach,6*reach))
        for side,out in (("l",.115),("r",-.115)):
            spec["foot_"+side][0].x = out
        spec["spine_01"],spec["spine_02"],spec["spine_03"] = (10,-1.5*reach,-4*reach),(9,0,-5*reach),(8,0,-5*reach)
        spec["neck_01"],spec["head"] = (-12,0,4*reach),(-26,5*reach,5*reach)
        spec["curl"] = (26,34,20)
        spec["free"] = {"r":((-.20,-.56-.16*reach,chest-.12+.07*reach),(.10,-1,-.05),(.25,-.1,-1)),"l":((.20,-.56+.16*reach,chest-.12-.07*reach),(-.10,-1,-.05),(-.25,-.1,-1))}
        spec["elbows"] = {"r":Vector((-.75,.20,chest-.35)),"l":Vector((.75,.20,chest-.35))}
        return spec

    def attack(t):
        base = idle(0)
        up = smooth(0,.26,t)*(1-smooth(.34,.48,t))
        hit = smooth(.32,.47,t)*(1-smooth(.62,1,t))
        base["hips"] = ((.022*0,-.05*up*-1-.13*hit,-.075-.02*hit),(12-8*up+12*hit,0,-9-16*up+26*hit))
        base["spine_02"] = (12-12*up+12*hit,0,3-14*up+20*hit)
        base["spine_03"] = (11-12*up+10*hit,3,5-14*up+20*hit)
        base["head"] = (-22+4*up-6*hit,10-10*hit,4+20*up-26*hit)
        base["foot_l"] = (Vector((.145,-.13-.10*hit,ankle)),0,16)
        rest = [Vector(v) for v in base["free"]["r"]]
        high = [Vector((-.40,-.02,chest+.40)),Vector((.1,-.45,1)),Vector((.3,-1,-.2))]
        low = [Vector((.16,-.66,chest-.16)),Vector((.55,-.75,-.35)),Vector((.5,.2,-1))]
        base["free"]["r"] = tuple(a.lerp(b,up).lerp(c,hit) for a,b,c in zip(rest,high,low))
        base["elbows"] = {"r":Vector((-.85,.25,chest+.05)),"l":down["l"]}
        return base

    def stagger(t):
        hit = smooth(0,.2,t)*(1-smooth(.4,1,t))
        base = idle(0)
        base["hips"] = ((0,.17*hit,-.075-.07*hit),(12-26*hit,0,-9-26*hit))
        base["spine_02"],base["spine_03"] = (12-30*hit,0,3-22*hit),(11-30*hit,3,5-22*hit)
        base["head"] = (-22+44*hit,10-14*hit,4+18*hit)
        base["free"] = {"r":(tuple(Vector(base["free"]["r"][0])+Vector((-.22,.10,.30))*hit),(-.3,-.6,-.6),(1,-.2,0)),"l":(tuple(Vector(base["free"]["l"][0])+Vector((.24,.02,.36))*hit),(.3,-.7,-.5),(-1,-.2,0))}
        return base
    return {"idle":(idle,120),"run":(rush,20),"attack":(attack,30),"stagger":(stagger,14)}


def animate(scene, rig, poser, table):
    solved = {}
    for name,(pose,count) in table.items():
        solved[name] = []
        for i in range(count+1):
            poser.pose(pose(i/count))
            solved[name].append(poser.record())
    for bone in rig.pose.bones:
        for item in list(bone.constraints):
            bone.constraints.remove(item)
    rig.animation_data_create()
    for name,rows in solved.items():
        action = bpy.data.actions.new(name)
        rig.animation_data.action = action
        last = {}
        for i,row in enumerate(rows):
            for bone in rig.pose.bones:
                move,spin = row[bone.name]
                if bone.name in last and last[bone.name].dot(spin)<0:
                    spin.negate()
                last[bone.name] = spin.copy()
                bone.rotation_quaternion = spin
                bone.keyframe_insert("rotation_quaternion",frame=i)
                if bone.name=="pelvis":
                    bone.location = move
                    bone.keyframe_insert("location",frame=i)
                else:
                    bone.location = (0,0,0)
        track = rig.animation_data.nla_tracks.new()
        track.name = name
        track.strips.new(name,0,action)
    rig.animation_data.action = None


def shoot(scene, opt, rig, whole, table):
    world = bpy.data.worlds.new("Sky")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (.42,.48,.58,1)
    world.node_tree.nodes["Background"].inputs[1].default_value = .7
    scene.world = world
    sun = bpy.data.objects.new("Sun",bpy.data.lights.new("Sun","SUN"))
    sun.data.energy = 4.5
    sun.data.color = (1,.9,.76)
    sun.rotation_euler = (.9,-.3,-.7)
    scene.collection.objects.link(sun)
    ground = bpy.data.objects.new("Ground",bpy.data.meshes.new("Ground"))
    ground.data.from_pydata([(-9,-9,0),(9,-9,0),(9,9,0),(-9,9,0)],[],[(0,1,2,3)])
    scene.collection.objects.link(ground)
    camera = bpy.data.objects.new("Camera",bpy.data.cameras.new("Camera"))
    scene.collection.objects.link(camera)
    scene.camera = camera
    scene.render.engine = "CYCLES"
    scene.cycles.samples = int(opt.get("--samples",10))
    scene.cycles.use_denoising = True
    scene.render.resolution_x,scene.render.resolution_y = 480,720
    scene.view_settings.view_transform = "AgX"
    views = {"front":((-.9,-3.6,1.35),(0,-.1,.98)),"side":((-3.7,-.5,1.3),(0,-.1,.98)),"back":((1.6,3.3,1.6),(0,0,.98)),"face":((-.45,-1.30,1.78),(0,-.06,1.70)),"eyes":((-.30,-.78,2.02),(0,-.06,1.97)),"gun":((-.85,-1.5,1.65),(-.05,-.3,1.50))}
    index = 0
    for spec in opt.get("--shots","idle:0:front,idle:0:face,idle:0:back,attack:20:front,attack:20:gun,run:0:side,run:5:side,run:10:front").split(","):
        clip,frame,view = spec.split(":")
        for track in rig.animation_data.nla_tracks:
            track.mute = track.name!=clip
        scene.frame_set(int(frame))
        camera.location = views[view][0]
        camera.rotation_euler = (Vector(views[view][1])-Vector(views[view][0])).to_track_quat("-Z","Y").to_euler()
        scene.render.filepath = opt["--preview"].replace(".png","_%d.png" % index)
        bpy.ops.render.render(write_still=True)
        index += 1


def finish(scene, rig, parts, rigid, bones, opt, asset, size, output):
    # The rifle is skinned to the right hand, so set it in that hand at rest.
    frame = hand_frame(bones,"r")
    grip_frame = Matrix((Vector((0,0,1)),Vector((.10,-.90,-.42)),Vector((1,0,0)))).transposed()
    along = Vector((.10,-.90,-.42)).normalized()
    palm = (Vector((1,0,0))-along*along.x).normalized()
    held = Matrix((along.cross(palm),along,palm)).transposed()
    spin = (frame@held.inverted()).to_4x4()
    gun_rest = Matrix.Translation(bones["hand_r"][0])@spin@Matrix.Translation(-Vector((-.030,.092,.004)))
    for name,bone in rigid.items():
        if bone=="Gun":
            parts[name].data.transform(gun_rest)
    skinning(parts,rigid,rig)
    whole = join(scene,parts,paints(asset))
    modifier = whole.modifiers.new("Armature","ARMATURE")
    modifier.object = rig
    whole.parent = rig
    poser = Poser(scene,rig,bones)
    animate(scene,rig,poser,clips(bones))
    print("TRIANGLES",sum(len(p.vertices)-2 for p in whole.data.polygons),flush=True)
    if "--preview" in opt:
        shoot(scene,opt,rig,whole,None)
        return
    modifier.show_render = modifier.show_viewport = False
    scene.render.engine = "CYCLES"
    finish_atlas([whole],output.with_suffix(""),size,.05)
    modifier.show_render = modifier.show_viewport = True
    for bone in list(rig.data.bones):
        if bone.name in NAMES:
            bone.name = NAMES[bone.name]
    rig.name = "Skeleton"
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    whole.select_set(True)
    scene.render.fps = FPS
    bpy.ops.export_scene.gltf(filepath=str(output),export_format="GLTF_SEPARATE",use_selection=True,export_yup=True,export_tangents=True,
        export_animations=True,export_animation_mode="NLA_TRACKS",export_force_sampling=False,export_keep_originals=True)
    # Full desert sun washes mid tones out, so the fighters are printed darker than their paint.
    tint = {"raider":(.60,.57,.55),"ghoul":(.62,.54,.47),"ticket":(.90,.95,1.0)}.get(WHO,(1,1,1))
    sheet = json.loads(output.read_text())
    for row in sheet["materials"]:
        row["pbrMetallicRoughness"]["baseColorFactor"] = [*tint,1]
    output.write_text(json.dumps(sheet))
    # The figure is modelled at 2.17 m; bring it to 1.80 m.
    resize(output,.83)
    print("EXPORTED",output)
