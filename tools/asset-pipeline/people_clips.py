"""Sample motion files into plain arrays for build_people.py. Run inside Blender.

blender -b -P people_clips.py -- --motions DIR --library ual1.glb --out DIR
DIR holds the Microsoft Rocketbox clips (MIT) as <name>.fbx; the library is Quaternius' UAL1 (CC0).
"""
from pathlib import Path
import sys

import bpy
import numpy as np

ARGS = sys.argv[sys.argv.index("--")+1:]
OPT = dict(zip(ARGS[::2],ARGS[1::2]))
OUT = Path(OPT["--out"])
RATE = 15

SIDES = (("L","l","Left"),("R","r","Right"))
BIPED = {"Pelvis":"Hips","Spine":"Spine","Spine1":"Chest","Spine2":"UpperChest","Neck":"Neck","Head":"Head","MJaw":"Jaw"}
UNREAL = {"pelvis":"Hips","spine_01":"Spine","spine_02":"Chest","spine_03":"UpperChest","neck_01":"Neck","Head":"Head"}
for big,low,name in SIDES:
    BIPED.update({big+" Clavicle":name+"Shoulder",big+" UpperArm":name+"UpperArm",big+" Forearm":name+"LowerArm",big+" Hand":name+"Hand",
        big+" Thigh":name+"UpperLeg",big+" Calf":name+"LowerLeg",big+" Foot":name+"Foot",big+" Toe0":name+"Toes"})
    UNREAL.update({"clavicle_"+low:name+"Shoulder","upperarm_"+low:name+"UpperArm","lowerarm_"+low:name+"LowerArm","hand_"+low:name+"Hand",
        "thigh_"+low:name+"UpperLeg","calf_"+low:name+"LowerLeg","foot_"+low:name+"Foot","ball_"+low:name+"Toes"})
    for i,(finger,other) in enumerate((("Thumb","thumb"),("Index","index"),("Middle","middle"),("Ring","ring"),("Little","pinky"))):
        for j,joint in enumerate(("Metacarpal","Proximal","Distal") if i==0 else ("Proximal","Intermediate","Distal")):
            BIPED["%s Finger%d%s" % (big,i,j or "")] = name+finger+joint
            UNREAL["%s_0%d_%s" % (other,j+1,low)] = name+finger+joint
BIPED = {"Bip01 "+k:v for k,v in BIPED.items()}


def turns(matrix):
    return np.array(matrix.to_3x3().normalized())


def sample(rig, names, first, last, fps):
    """World rotation of every bone and the way of the hips, at RATE."""
    scene = bpy.context.scene
    bones = [(rig.pose.bones[k],v) for k,v in names.items() if k in rig.pose.bones]
    count = max(2,int(round((last-first)/fps*RATE))+1)
    spin = np.zeros((count,len(bones),3,3),np.float32)
    way = np.zeros((count,3),np.float32)
    for i in range(count):
        at = first+(last-first)*i/(count-1)
        scene.frame_set(int(at),subframe=at-int(at))
        world = rig.matrix_world
        for j,(bone,name) in enumerate(bones):
            m = world@bone.matrix
            spin[i,j] = turns(m)
            if name=="Hips":
                way[i] = m.translation
    return [v for _,v in bones],spin,way


def main():
    OUT.mkdir(parents=True,exist_ok=True)
    for path in sorted(Path(OPT["--motions"]).glob("*.fbx")):
        target = OUT/(path.stem+".npz")
        if target.exists():
            continue
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.fbx(filepath=str(path))
        rig = next(o for o in bpy.data.objects if o.type=="ARMATURE")
        first,last = rig.animation_data.action.frame_range
        # Nothing longer than twelve seconds is ever used.
        last = min(last,first+360)
        names,spin,way = sample(rig,BIPED,first,last,bpy.context.scene.render.fps)
        np.savez_compressed(target,names=names,spin=spin,way=way)
        print("CLIP",path.stem,len(spin),way[0],way[-1])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=OPT["--library"])
    rig = next(o for o in bpy.data.objects if o.type=="ARMATURE")
    for track in rig.animation_data.nla_tracks:
        track.mute = True
    rest = {v:rig.matrix_world@rig.data.bones[k].matrix_local for k,v in UNREAL.items() if k in rig.data.bones}
    for name in ("Pistol_Idle_Loop","Pistol_Aim_Neutral","Pistol_Shoot","Death01","Hit_Chest","Fixing_Kneeling","Crouch_Idle_Loop",
            "Idle_Loop","Walk_Loop","Jog_Fwd_Loop","Punch_Cross","Sword_Attack","Hit_Head"):
        action = next(a for a in bpy.data.actions if a.name.startswith(name))
        rig.animation_data.action = action
        if action.slots:
            rig.animation_data.action_slot = action.slots[0]
        names,spin,way = sample(rig,UNREAL,*action.frame_range,bpy.context.scene.render.fps)
        np.savez_compressed(OUT/("ual_"+name+".npz"),names=names,spin=spin,way=way,
            rest=np.array([turns(rest[n]) for n in names]),joint=np.array([rest[n].translation for n in names]))
        print("CLIP",name,len(spin),way[0],way[-1])


main()
