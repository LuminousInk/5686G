"""Build the yard's cast from one body: masked raider, ghoul, Ticket and the Dealer.

blender -b --python tools/asset-pipeline/build_raider.py -- --packs DIR [--who ghoul] [--preview out.png] [--clip out.png]
Needs the MPFB 2 extension and the CC0 MakeHuman packs system_assets, shirts01, pants01 and shoes01,
unpacked under DIR. Writes src/archive/characters/raider.gltf. Metres, +Y up, +Z forward.
"""
import math
from pathlib import Path
import random
import sys

import addon_utils
import bpy
import bmesh
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

ARGS = sys.argv[sys.argv.index("--")+1:]
OPT = dict(zip(ARGS[::2],ARGS[1::2]))
PACKS = Path(OPT["--packs"])
WHO = OPT.get("--who","raider")
SIZE = int(OPT.get("--size",2048))
OUTPUT = Path(__file__).resolve().parents[2]/("src/archive/characters/%s.gltf" % WHO)
random.seed(7)
bpy.ops.wm.read_factory_settings(use_empty=True)
addon_utils.enable("bl_ext.user_default.mpfb",default_set=True)
from bl_ext.user_default.mpfb.services.humanservice import HumanService
from bl_ext.user_default.mpfb.services.targetservice import TargetService

scene = bpy.context.scene


def asset(name):
    return str(next(PACKS.rglob(name)))


traits = TargetService.get_default_macro_info_dict()
traits.update(gender=1.0,age=.62,muscle=.72,weight=.46,proportions=.62,height=.56)
if WHO=="ghoul":
    traits.update(age=.86,muscle=.44,weight=.20,height=.52)
elif WHO=="ticket":
    traits.update(age=.78,muscle=.60,weight=.74,height=.50)
traits["race"] = {"caucasian":.7,"african":.15,"asian":.15}
body = HumanService.create_human(macro_detail_dict=traits,scale=.1232)
rig = HumanService.add_builtin_rig(body,"game_engine")
wear = {}
for key,file in (("shirt","toigo_fisherman_sweater.mhclo"),("pants","cortu_cargo_pants.mhclo"),("boots","culturalibre_male_boots.mhclo")):
    wear[key] = HumanService.add_mhclo_asset(asset(file),body,subdiv_levels=1,material_type="MAKESKIN")
if WHO=="ghoul":
    wear["eyes"] = HumanService.add_mhclo_asset(asset("low-poly.mhclo"),body,subdiv_levels=1,material_type="MAKESKIN")
bpy.context.view_layer.update()
print("RIG",rig.matrix_world.translation[:],body.dimensions[:],{k:v.name for k,v in wear.items()})


# Freeze shape without the armature so later parts can measure the clothed body.
def freeze(source, name, keep=None):
    for mod in source.modifiers:
        if mod.type=="ARMATURE":
            mod.show_viewport = False
    bpy.context.view_layer.update()
    evaluated = source.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mesh = bpy.data.meshes.new_from_object(evaluated,preserve_all_data_layers=True,depsgraph=bpy.context.evaluated_depsgraph_get())
    mesh.transform(source.matrix_world)
    ob = bpy.data.objects.new(name,mesh)
    for group in source.vertex_groups:
        ob.vertex_groups.new(name=group.name)
    scene.collection.objects.link(ob)
    if keep:
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.delete(bm,geom=[v for v in bm.verts if not keep(v.co)],context="VERTS")
        bm.to_mesh(mesh)
        bm.free()
    for face in mesh.polygons:
        face.use_smooth = True
    return ob


if WHO=="ghoul":
    # Bare shins stay: only the helper geometry is masked off.
    for mod in body.modifiers:
        if mod.type=="MASK" and "elper" not in mod.name:
            print("MASK",mod.name)
            mod.show_viewport = mod.show_render = False
BONES = {b.name:(rig.matrix_world@b.head_local,rig.matrix_world@b.tail_local) for b in rig.data.bones}
skin = freeze(body,"Skin")
shirt = freeze(wear["shirt"],"Shirt")
pants = freeze(wear["pants"],"Pants")
boots = freeze(wear["boots"],"Boots")
for ob in (body,*wear.values()):
    ob.hide_render = True
    ob.hide_set(True)
sys.path.insert(0,str(Path(__file__).parent))
from shapes import PARTS, RIGID, add, apply, box, modify, turned
PARTS.update({"Skin":skin,"Shirt":shirt,"Pants":pants,"Boots":boots})
if "eyes" in wear:
    PARTS["Eyes"] = freeze(wear["eyes"],"Eyes")


def tree_of(*items):
    verts,faces = [],[]
    for ob in items:
        base = len(verts)
        verts += [v.co.copy() for v in ob.data.vertices]
        faces += [[base+i for i in p.vertices] for p in ob.data.polygons]
    return BVHTree.FromPolygons(verts,faces)


# Patch of clothing lifted off the body: scrap plate, wraps and the sack mask start here.
def lift(name, source, inside, gap, smooth=0, thick=0.0, crumple=0.0, scale=24, bone=None):
    bm = bmesh.new()
    for ob in source:
        bm.from_mesh(ob.data)
    bmesh.ops.delete(bm,geom=[f for f in bm.faces if not inside(f.calc_center_median())],context="FACES")
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context="VERTS")
    bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=.0004)
    for i in range(smooth):
        bmesh.ops.smooth_vert(bm,verts=[v for v in bm.verts if not v.is_boundary],factor=.5,use_axis_x=True,use_axis_y=True,use_axis_z=True)
        edge = [v for v in bm.verts if v.is_boundary]
        moved = {}
        for v in edge:
            near = [e.other_vert(v).co for e in v.link_edges if e.is_boundary]
            if len(near)==2:
                moved[v] = v.co*.5+(near[0]+near[1])*.25
        for v,co in moved.items():
            v.co = co
    bm.normal_update()
    for v in bm.verts:
        wave = noise.noise(v.co*scale)*crumple+noise.noise(v.co*scale*2.7)*crumple*.4
        v.co += v.normal*(gap+wave)
    for layer in list(bm.loops.layers.uv.values()):
        bm.loops.layers.uv.remove(layer)
    for layer in list(bm.verts.layers.deform.values()):
        bm.verts.layers.deform.remove(layer)
    ob = add(name,bm,bone)
    if thick:
        modify(ob,"SOLIDIFY",thickness=thick,offset=1)
        modify(ob,"BEVEL",width=thick*.35,segments=2,limit_method="ANGLE",angle_limit=math.radians(50))
        apply(ob)
        for face in ob.data.polygons:
            face.use_smooth = True
    return ob


def trim(ob, out):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if out(v.co)],context="VERTS")
    bm.to_mesh(ob.data)
    bm.free()


def trim_copy(ob, out):
    copy = bpy.data.objects.new("Copy",ob.data.copy())
    trim(copy,out)
    return copy


# Closed ribbon around the figure where a plane meets it.
def strap(name, centre, normal, wide, thick, solid, gap=.003, sides=72, bone=None, start=.6):
    normal = Vector(normal).normalized()
    side = normal.cross(Vector((0,1,0)))
    side = (side if side.length>.1 else Vector((1,0,0))).normalized()
    front = side.cross(normal).normalized()
    reach = []
    for i in range(sides):
        a = math.tau*i/sides
        way = side*math.cos(a)+front*math.sin(a)
        far = []
        for lift_by in (-.4,0,.4):
            origin = Vector(centre)+normal*wide*lift_by+way*start
            hit = solid.ray_cast(origin,-way,start)
            far.append((hit[0]-Vector(centre)).dot(way) if hit[0] else 0)
        reach.append((way,max(far)))
    smooth = [max(reach[i-1][1]*.98,reach[i][1],reach[(i+1)%sides][1]*.98) for i in range(sides)]
    smooth = [(smooth[i-1]+2*smooth[i]+smooth[(i+1)%sides])/4 for i in range(sides)]
    bm = bmesh.new()
    loops = []
    for h,out in ((-.5,0),(-.5,1),(-.42,1.25),(.42,1.25),(.5,1),(.5,0)):
        ring = []
        for i in range(sides):
            way = reach[i][0]
            ring.append(bm.verts.new(Vector(centre)+way*(smooth[i]+gap+out*thick)+normal*h*wide))
        loops.append(ring)
    for a,b in zip(loops,loops[1:]+loops[:1]):
        for i in range(sides):
            bm.faces.new((a[i],a[(i+1)%sides],b[(i+1)%sides],b[i]))
    ob = add(name,bm,bone)
    return ob,[(way,s+gap+thick*1.25) for (way,_),s in zip(reach,smooth)]


head,top = BONES["head"]
neck = BONES["neck_01"][0]
chest = BONES["spine_03"][0]
hip = BONES["pelvis"][0]
hand = BONES["hand_l"][0]
eye = Vector((0,0,head.z+(top.z-head.z)*.40))
if WHO!="ghoul":
    # Sack mask: the head shape softened until features only hint through the cloth.
    mask = lift("Mask",[skin],lambda p: p.z>neck.z-.012+(p.y-neck.y)*.30 and abs(p.x)<.125,.0125,26,0,.0045,30,"head")
    modify(mask,"SUBSURF",levels=1)
    tex = bpy.data.textures.new("Folds","CLOUDS")
    tex.noise_scale = .03
    modify(mask,"DISPLACE",texture=tex,strength=.008,mid_level=.5)
    apply(mask)
    # Gathered folds run down to the cord, with a stitched seam over the crown.
    for v in mask.data.vertices:
        low = max(0,min(1,(neck.z+.115-v.co.z)/.10))
        a = math.atan2(v.co.x,v.co.y-neck.y)
        way = Vector((v.co.x,v.co.y-neck.y-.01,0)).normalized()
        v.co += way*(low*.0052*(math.sin(a*17+math.sin(a*5)*1.3)+.35)+low*(1-low)*.030)
        v.co += v.normal*.0022*math.exp(-(v.co.x/.0032)**2)
    for face in mask.data.polygons:
        face.use_smooth = True
    # The face under the sack is never seen.
    bm = bmesh.new()
    bm.from_mesh(skin.data)
    bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.calc_center_median().z>neck.z+.055 and abs(f.calc_center_median().x)<.13],context="FACES")
    bm.to_mesh(skin.data)
    bm.free()
    solid = tree_of(mask,skin)
    trim(skin,lambda p: p.z<neck.z-.05 and abs(p.x)<abs(hand.x)-.075)
    cord,_ = strap("Cord",neck+Vector((0,-.004,.026)),(0,-.30,1),.013,.005,solid,.001,bone="neck_01")
    band,ring = strap("GoggleBand",Vector((0,head.y-.01,eye.z+.004)),(0,.06,1),.026,.0025,solid,.0015,bone="head")
    for s in (-1,1):
        hit = solid.ray_cast(Vector((s*.034,-1,eye.z)),Vector((0,1,0)))[0]
        way = Vector((s*.28,-1,-.02)).normalized()
        turned("Goggle%d" % s,hit-way*.012,hit+way*.022,[(.031,0),(.031,.42),(.029,.5),(.0295,.9),(.0275,1),(.0235,1),(.0225,.86)],"head",32)
        turned("Lens%d" % s,hit+way*.013,hit+way*.0185,[(.0232,0),(.0232,.5),(.016,.85),(.006,1)],"head",28)
    nose = solid.ray_cast(Vector((0,-1,eye.z)),Vector((0,1,0)))[0]
    box("Bridge",nose+Vector((0,-.012,0)),(.024,.010,.010),bone="head",bevel=.003)

else:
    # Rotted cloth: sleeves gone, holes eaten through, and the skin tucked in where cover remains.
    eaten = lambda p,cut: noise.noise(p*7)+.45*noise.noise(p*23)>cut
    trim(shirt,lambda p: abs(p.x)>.33+.05*noise.noise(p*14) or eaten(p,.40) or p.z<hip.z+.03+.05*noise.noise(p*11))
    trim(pants,lambda p: eaten(p,.47) or p.z<BONES["calf_l"][0].z-.13+.08*noise.noise(p*13))
    cover = tree_of(shirt,pants,boots)
    for v in skin.data.vertices:
        if cover.ray_cast(v.co,v.normal,.035)[0]:
            v.co -= v.normal*.007
        elif abs(v.co.x)<.62:
            v.co += v.normal*.004*noise.noise(v.co*34)

torso = tree_of(shirt,pants)
if WHO=="raider":
    # Hammered plate over the breast, a second scrap over the back.
    plate = lift("Plate",[shirt],lambda p: p.y<chest.y-.02 and chest.z+.045<p.z<chest.z+.265-abs(p.x)*.35 and abs(p.x)<.165,.019,6,.0035,.0035,16,"spine_03")
    rear = lift("Rear",[shirt],lambda p: p.y>chest.y+.035 and chest.z+.05<p.z<chest.z+.25 and abs(p.x)<.135,.018,8,.0035,.003,18,"spine_03")
    armoured = tree_of(shirt,pants,plate,rear)
    for s in (-1,1):
        brace,_ = strap("Brace%d" % s,Vector((s*.100,chest.y+.01,chest.z+.03)),(1,0,s*.10),.036,.004,armoured,.0015,sides=110,start=.5)
        trim(brace,lambda p: p.z<hip.z+.062)
belt,loop = strap("Belt",Vector((0,hip.y,hip.z+.045)),(0,.05,1),.046,.005,torso,.003,bone="pelvis")
for i,(a,wide) in enumerate(((.60,.075),(.70,.06),(.88,.075),(.12,.07),(.02,.06),(.36,.09)) if WHO!="ghoul" else ()):
    way,far = loop[int(a*len(loop))%len(loop)]
    turn = Matrix((Vector((0,0,1)).cross(way).normalized(),way,Vector((0,0,1)))).transposed()
    at = Vector((0,hip.y,hip.z+.018))+way*(far+.016)
    box("Pouch%d" % i,at,(wide,.042,.092),turn,"pelvis",.009,.92)
    box("Flap%d" % i,at+Vector((0,0,.032))+way*.003,(wide+.006,.045,.040),turn,"pelvis",.008,.95)
way,far = loop[int(.75*len(loop))]
box("Buckle",Vector((0,hip.y,hip.z+.045))+way*(far+.002),(.05,.006,.052),None,"pelvis",.002)
if WHO=="raider":
    # Tyre-tread shoulder guard on the leading arm.
    sho,elb = BONES["upperarm_l"]
    run = (elb-sho).normalized()
    arms = tree_of(shirt)
    for i in range(3):
        centre = sho+run*(.018+.050*i)
        bm = bmesh.new()
        out = Vector((run.z*-1,0,run.x)).normalized()
        if out.z<0:
            out.negate()
        fore = run.cross(out).normalized()
        rings = []
        for w in (-.030,-.026,.026,.030):
            ring_v = []
            for k in range(25):
                a = math.radians(-105+210*k/24)
                way = out*math.cos(a)+fore*math.sin(a)
                tread = .004 if (k%3==0 and abs(w)<.028) else 0
                r = .088-.006*i+tread-(.004 if abs(w)>.028 else 0)
                ring_v.append(bm.verts.new(centre+run*w*(1.05)+way*r+out*(.004*(2-i))))
            rings.append(ring_v)
        for a,b in zip(rings,rings[1:]):
            for k in range(24):
                bm.faces.new((a[k],a[k+1],b[k+1],b[k]))
        guard = add("Tyre%d" % i,bm,"upperarm_l")
        modify(guard,"SOLIDIFY",thickness=.008,offset=-1)
        apply(guard)
        guard.data.set_sharp_from_angle(angle=math.radians(35))
if WHO in ("raider","dealer"):
    arms = tree_of(shirt)
    # Strapped forearms.
    for side in "lr":
        a,b = BONES["lowerarm_"+side]
        run = (b-a).normalized()
        for i in range(7):
            t = .34+i*.085
            tilt = Vector((0,.22*(-1)**i,.12*(-1)**i))
            strap("Wrap%s%d" % (side,i),a.lerp(b,t),run+tilt,.030,.0022,arms if t<.75 else tree_of(shirt,skin),.0025,28,"lowerarm_"+side,.12)
if WHO=="raider":
    # Scrap knee cup, strapped over the trousers.
    kn = BONES["calf_r"][0]
    front = tree_of(pants).ray_cast(Vector((kn.x,-1,kn.z)),Vector((0,1,0)))[0]
    turned("Knee",front+Vector((0,.026,0)),front+Vector((0,-.026,.002)),[(.062,0),(.066,.1),(.062,.35),(.046,.72),(.020,.97),(.004,1)],"calf_r",18)
    for i,z in enumerate((-.03,.034)):
        strap("BraceKnee%d" % i,kn+Vector((0,0,z)),(0,.1,1),.020,.003,tree_of(trim_copy(pants,lambda p: p.x*kn.x<0)),.002,40,"calf_r",.16)
# Trousers fall over the boots, so the shafts go.
ankle = BONES["foot_l"][0]
trim(boots,lambda p: p.z>ankle.z+.075)
if WHO=="raider":
    # Pipe rifle, built along -Y in the right hand, then placed by the pose rig.
    grip = Vector((0,0,0))
    GUN = "Gun"
    def piece(ob):
        RIGID[ob.name] = GUN
    piece(turned("Barrel",(0,-.16,.062),(0,-.68,.062),[(.0125,0),(.0125,.93),(.0155,.935),(.0155,1),(.010,1),(.009,.95)]))
    piece(turned("Tube",(0,-.14,.036),(0,-.50,.036),[(.0095,0),(.0095,.96),(.012,.965),(.012,1)]))
    piece(box("Receiver",Vector((0,-.075,.052)),(.036,.20,.056),bevel=.003))
    piece(box("Bolt",Vector((.024,-.07,.066)),(.030,.012,.012),bevel=.003))
    piece(turned("Knob",(.036,-.07,.066),(.052,-.07,.066),[(.007,0),(.010,.4),(.008,1)]))
    piece(turned("Scope",(0,.0,.108),(0,-.17,.108),[(.017,0),(.017,.12),(.0125,.2),(.0125,.75),(.019,.86),(.019,1),(.015,1),(.014,.9)]))
    for y in (-.045,-.115):
        piece(box("Mount%d" % int(-y*1000),Vector((0,y,.088)),(.014,.018,.026),bevel=.002))
    piece(box("Handle",Vector((0,.018,-.012)),(.028,.040,.105),Matrix.Rotation(math.radians(-16),3,"X"),bevel=.009))
    piece(box("Stock",Vector((0,.135,.030)),(.030,.250,.044),Matrix.Rotation(math.radians(9),3,"X"),bevel=.010))
    piece(box("Butt",Vector((0,.262,.008)),(.034,.026,.116),Matrix.Rotation(math.radians(6),3,"X"),bevel=.007))
    piece(box("Magazine",Vector((0,-.105,-.028)),(.022,.050,.115),Matrix.Rotation(math.radians(12),3,"X"),bevel=.003))
    piece(box("Foregrip",Vector((0,-.335,.044)),(.036,.17,.040),bevel=.010))
    for y in (-.262,-.30,-.372,-.41):
        piece(turned("Tape%d" % int(-y*1000),(0,y,.050),(0,y-.016,.050),[(.026,0),(.0268,.5),(.026,1)]))
    for name in ("Trigger",):
        piece(box(name,Vector((0,-.022,.012)),(.006,.008,.026),bevel=.002))
    piece(box("Guard",Vector((0,-.030,-.002)),(.008,.062,.004),bevel=.0015))
if WHO in ("ticket","dealer"):
    # Hats sit on the mask, measured rather than guessed.
    shell = tree_of(PARTS["Mask"])
    crown = shell.ray_cast(Vector((0,head.y-.01,top.z+.3)),Vector((0,0,-1)))[0]
    level = eye.z+.052
    span = [(shell.ray_cast(Vector((0,head.y-.01,level))+way,-way)[0]-Vector((0,head.y-.01,level))).dot(way) for way in (Vector((1,0,0)),Vector((0,1,0)),Vector((0,-1,0)))]
    middle = Vector((0,head.y-.01+(span[1]-span[2])*.5,level))
    wide,deep = span[0]+.010,(span[1]+span[2])*.5+.010
    rise = crown.z-level+.012
    rows = ([(1.0,0),(1.02,.02),(1.04,.35),(1.10,.62),(1.04,.86),(.70,1.02),(.2,1.05)] if WHO=="ticket"
        else [(1.86,-.06),(1.84,-.02),(1.45,-.05),(1.10,.0),(1.01,.05),(.99,.5),(.93,.95),(.78,1.12),(.40,1.02),(.05,.98)])
    bm = bmesh.new()
    rings = []
    for r,t in rows:
        ring = []
        for i in range(48):
            a = math.tau*i/48
            p = middle+Vector((math.cos(a)*wide*r,math.sin(a)*deep*r,t*rise))
            if r>1.2:
                p.z += .050*(r-1.1)*abs(math.cos(a))**2.2-.020*(r-1.1)*abs(math.sin(a))+.006*noise.noise(p*9)
            ring.append(bm.verts.new(p+Vector((0,0,.004*noise.noise(p*17)))))
        rings.append(ring)
    for a,b in zip(rings,rings[1:]):
        for i in range(48):
            bm.faces.new((a[i],a[(i+1)%48],b[(i+1)%48],b[i]))
    bm.faces.new(rings[-1])
    hat = add("Hat",bm,"head")
    modify(hat,"SOLIDIFY",thickness=.004,offset=1)
    modify(hat,"SUBSURF",levels=1)
    apply(hat)
    hatband,_ = strap("BraceHat",middle+Vector((0,0,.016)),(0,.02,1),.024,.002,tree_of(hat),.0015,48,"head",.3)
    if WHO=="ticket":
        bm = bmesh.new()
        lip = []
        for r in (.96,1.25,1.52,1.56):
            lip.append([bm.verts.new(middle+Vector((math.sin(math.radians(a))*wide*(1+(r-1)*.30),-math.cos(math.radians(a))*deep*(1+(r-1)*math.cos(math.radians(a))**.5),.036-(r-.96)*.042-.02*abs(a/72)**2))) for a in range(-72,73,8)])
        for a,b in zip(lip,lip[1:]):
            for i in range(len(a)-1):
                bm.faces.new((a[i],a[i+1],b[i+1],b[i]))
        peak = add("BracePeak",bm,"head")
        modify(peak,"SOLIDIFY",thickness=.004,offset=0)
        apply(peak)
        lift("Apron",[shirt,pants],lambda p: p.y<hip.y-.005 and hip.z-.33<p.z<chest.z+.235 and abs(p.x)<.165-.06*max(0,(p.z-chest.z)/.235),.016,34,.0035,.004,14)
        strap("BraceApron",Vector((0,hip.y,hip.z+.085)),(0,.05,1),.028,.004,tree_of(shirt,pants,PARTS["Apron"]),.002,bone="pelvis")
        for s in (-1,1):
            brace,_ = strap("BraceNeck%d" % s,Vector((s*.095,chest.y+.01,chest.z+.03)),(1,0,s*.30),.026,.003,tree_of(shirt,PARTS["Apron"]),.0015,sides=110,start=.5)
            trim(brace,lambda p: p.z<chest.z+.17)
    else:
        lift("Vest",[shirt],lambda p: hip.z+.03<p.z<chest.z+.44 and abs(p.x)<.182 and not (p.y<chest.y-.02 and abs(p.x)<.012+.075*max(0,(p.z-chest.z-.10)/.24)),.021,3,.004,.004,15)
        for i in range(3):
            strap("Scarf%d" % i,neck+Vector((0,-.006-.004*i,.052-.026*i)),(.10*(-1)**i,-.34,1),.036,.012+.004*i,tree_of(PARTS["Mask"],shirt),.002+.004*i,64,"neck_01")
import raider_rig
raider_rig.WHO = WHO
raider_rig.finish(scene,rig,PARTS,RIGID,BONES,OPT,asset,SIZE,OUTPUT)
