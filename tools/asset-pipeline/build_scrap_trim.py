"""Shared salvage trim sheet: a four metre board of real sheets, planks and strips, photographed flat."""
import math
import random

import bpy
import numpy as np
from mathutils import Matrix, Vector, noise

from worn_paint import BAKE, IMPORT, material

SIDE = 4.0
PITCH = .125
# Region: left, bottom, width, height in metres on the board.
CELLS = {}
for i,name in enumerate(("galv","teal","oxide","ochre")):
    CELLS[name] = (i*1.0,2.65,1.0,1.35)
for i in range(6):
    CELLS["car%d" % i] = (0,1.70+i*.1583,2.0,.1583)
    CELLS["raw%d" % i] = (2.0,1.70+i*.1583,2.0,.1583)
for i in range(2):
    CELLS["tar%d" % i] = (0,1.15+i*.275,2.0,.275)
for i,name in enumerate(("rust","dark","zinc","hazard","rail")):
    CELLS[name] = (2.0,1.15+i*.11,2.0,.11)
for i,name in enumerate(("sign","notice","tread","plate")):
    CELLS[name] = (i*1.0,.50,1.0,.65)
CELLS.update({"ticking":(0,0,1.0,.5),"blanket":(1.0,0,1.0,.5),"ash":(2.5,0,.5,.5),"rubble":(3.0,0,1.0,.5),
    "end_raw":(2.0,0,.25,.25),"end_car":(2.25,0,.25,.25),"end_tar":(2.0,.25,.25,.25),"glow":(2.25,.25,.25,.25)})
RIBBED = ("galv","teal","oxide","ochre")


def paints():
    steel = dict(bare=(.20,.18,.16),bare_metal=.7,grain=.5,wear=1.0)
    wood = dict(metal=0,wear=1.0,bare_metal=0,grain=.9,planks=True)
    rows = {
        "galv":dict(color=(.235,.232,.220),rough=.52,metal=.45,rust=1.35,**{**steel,"bare":(.33,.32,.30)}),
        "teal":dict(color=(.066,.128,.112),rough=.62,metal=0,rust=1.45,**steel),
        "oxide":dict(color=(.190,.047,.026),rough=.66,metal=0,rust=1.25,**steel),
        "ochre":dict(color=(.300,.170,.034),rough=.64,metal=0,rust=1.45,**steel),
        "car":dict(color=(.150,.050,.030),rough=.78,bare=(.215,.165,.115),**wood),
        "raw":dict(color=(.225,.155,.092),rough=.82,bare=(.32,.25,.17),**wood),
        "grey":dict(color=(.190,.160,.125),rough=.86,bare=(.28,.24,.19),**wood),
        "tar":dict(color=(.048,.036,.027),rough=.82,bare=(.12,.085,.055),**wood),
        "rust":dict(color=(.120,.050,.022),rough=.85,metal=.2,rust=1.9,**steel),
        "dark":dict(color=(.034,.032,.030),rough=.62,metal=.3,rust=1.1,**steel),
        "zinc":dict(color=(.240,.236,.222),rough=.45,metal=.6,rust=1.1,**steel),
        "black":dict(color=(.020,.019,.018),rough=.7,metal=0,rust=1.2,**steel),
        "rail":dict(color=(.260,.245,.230),rough=.32,metal=.9,rust=.9,**steel),
        "bone":dict(color=(.390,.350,.270),rough=.6,metal=0,rust=1.35,**steel),
        "tick_a":dict(color=(.330,.290,.215),rough=.95,metal=0,grain=.5,folds=.35),
        "tick_b":dict(color=(.075,.090,.110),rough=.95,metal=0,grain=.5,folds=.35),
        "wool":dict(color=(.110,.050,.034),rough=.97,metal=0,grain=.6,folds=.5),
        "band":dict(color=(.300,.235,.130),rough=.97,metal=0,grain=.6,folds=.5),
        "ash":dict(color=(.050,.046,.042),rough=.97,metal=0,grain=.9),
        "coal":dict(color=(.016,.014,.013),rough=.9,metal=0,grain=.9),
        "stone":dict(color=(.205,.185,.155),rough=.93,metal=0,grain=.9),
        "glass":dict(color=(.70,.50,.24),rough=.3,metal=0,grain=.1),
    }
    # Sheets are shot twice, sound and rotten, then mixed in broad patches.
    for name in RIBBED:
        rows[name+"_old"] = {**rows[name],"rust":2.15}
        rows[name] = {**rows[name],"rust":.85}
    return {name:material("trim_"+name,size=1.5,**row) for name,row in rows.items()}


def slab(name, x, y, wide, tall, paint, high=.02, bevel=.004, turn=0.0, low=-.05):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x+wide*.5,y+tall*.5,(high+low)*.5),rotation=(0,0,turn))
    ob = bpy.context.active_object
    ob.scale = (wide,tall,high-low)
    bpy.ops.object.transform_apply(location=True,rotation=False,scale=True)
    if bevel:
        mod = ob.modifiers.new("Bevel","BEVEL")
        mod.width,mod.segments = bevel,2
    ob.data.materials.append(paint)
    return ob


# Trapezoid ribs in step with the ones the pieces are really cut with.
def ribbed(x, y, wide, tall, paint):
    stops = []
    for i in range(round(wide/PITCH)):
        for t,d in ((0,0),(.22,0),(.36,1),(.64,1),(.78,0)):
            stops.append((x+(i+t)*PITCH,d*.02))
    stops.append((x+wide,0))
    rows = 24
    points = [(u,y+tall*j/rows,d+.005*noise.noise(Vector((u*4,(y+tall*j/rows)*4,x)))) for u,d in stops for j in range(rows+1)]
    faces = [(i*(rows+1)+j,(i+1)*(rows+1)+j,(i+1)*(rows+1)+j+1,i*(rows+1)+j+1) for i in range(len(stops)-1) for j in range(rows)]
    mesh = bpy.data.meshes.new("Sheet")
    mesh.from_pydata(points,[],faces)
    ob = bpy.data.objects.new("Sheet_"+paint.name,mesh)
    bpy.context.scene.collection.objects.link(ob)
    mesh.materials.append(paint)


def nail(x, y, paint):
    bpy.ops.mesh.primitive_cylinder_add(vertices=10,radius=.0055,depth=.006,location=(x,y,.021))
    bpy.context.active_object.data.materials.append(paint)


def words(text, x, y, tall, paint, high, squeeze=.9):
    curve = bpy.data.curves.new(text,"FONT")
    curve.body,curve.size,curve.extrude = text,tall*1.4,.0006
    curve.align_x,curve.align_y = "CENTER","CENTER"
    curve.space_character = 1.1
    ob = bpy.data.objects.new(text,curve)
    ob.location,ob.scale = (x,y,high),(squeeze,1,1)
    bpy.context.scene.collection.objects.link(ob)
    ob.data.materials.append(paint)


def board():
    rng = random.Random(4)
    p = paints()
    for name in RIBBED:
        ribbed(*CELLS[name],p[name])
    for i in range(6):
        for kind in ("car","raw"):
            x,y,w,h = CELLS["%s%d" % (kind,i)]
            paint = p["grey"] if kind=="raw" and i in (1,4) else p[kind]
            slab(kind,x-.01,y+.002,w+.02,h-.004,paint,.02+rng.random()*.002,.005)
            # A pair of nails every half metre, where the pieces cross their framing.
            for j in range(4):
                for side in (.27,.73):
                    nail(x+.04+j*.5+rng.uniform(-.006,.006),y+h*side,p["rust"])
    for i in range(2):
        x,y,w,h = CELLS["tar%d" % i]
        slab("tar",x-.01,y+.002,w+.02,h-.004,p["tar"],.02,.012)
    for name in ("rust","dark","zinc","hazard","rail"):
        x,y,w,h = CELLS[name]
        slab(name,x-.01,y+.001,w+.02,h-.002,p["ochre" if name=="hazard" else name],.02,.004)
    x,y,w,h = CELLS["hazard"]
    for i in range(13):
        ob = slab("stripe",-.036,-h*.5+.002,.072,h-.004,p["black"],.0206,0)
        ob.data.transform(Matrix(((1,.8,0,0),(0,1,0,0),(0,0,1,0),(0,0,0,1))))
        ob.location = (x+.08+i*.155,y+h*.5,ob.location.z)
    signs()
    for name in ("tread","plate"):
        x,y,w,h = CELLS[name]
        slab(name,x+.001,y+.001,w-.002,h-.002,p["dark" if name=="tread" else "rust"],.02,.004)
    x,y,w,h = CELLS["tread"]
    for i in range(20):
        for j in range(13):
            bar = slab("lug",0,0,.036,.010,p["dark"],.0235,.003)
            bar.rotation_euler.z = math.radians(45 if (i+j)%2 else -45)
            bar.location = (x+.025+i*.05,y+.025+j*.05,bar.location.z)
    x,y,w,h = CELLS["ticking"]
    for i in range(20):
        slab("tick",x+i*.05,y,.036,h,p["tick_a"],.02,0)
        slab("tick",x+i*.05+.036,y,.014,h,p["tick_b"],.02,0)
    x,y,w,h = CELLS["blanket"]
    slab("wool",x,y,w,h,p["wool"],.02,0)
    for at in (.06,.10,.36):
        slab("band",x,y+at,w,.022,p["band"],.0203,0)
    for name,ground,lump,count in (("ash","ash","coal",140),("rubble","stone","stone",420)):
        x,y,w,h = CELLS[name]
        slab(name,x,y,w,h,p[ground],.012,0)
        for i in range(count):
            size = rng.uniform(.012,.042)
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2,radius=size,location=(rng.uniform(x+size,x+w-size),rng.uniform(y+size,y+h-size),.012))
            rock = bpy.context.active_object
            rock.scale = (1,rng.uniform(.6,1),.45)
            rock.rotation_euler.z = rng.uniform(0,3)
            rock.data.materials.append(p[lump if rng.random()<.75 else ground])
    for name,paint in (("end_raw","raw"),("end_car","grey"),("end_tar","tar"),("glow","glass")):
        x,y,w,h = CELLS[name]
        slab(name,x+.001,y+.001,w-.002,h-.002,p[paint],.02,.004)


# Two painted plates off the yard's own signs.
def signs():
    p = {name[5:]:row[0] for name,row in BAKE.items() if name.startswith("trim_")}
    x,y,w,h = CELLS["sign"]
    slab("sign",x+.001,y+.001,w-.002,h-.002,p["bone"],.02,.005)
    slab("stripe",x+.03,y+.05,w-.06,.05,p["oxide"],.0206,0)
    words("TRACK 9",x+.5,y+.40,.20,p["black"],.0206,.66)
    words("SALVAGE LINE",x+.5,y+.18,.075,p["black"],.0206)
    x,y,w,h = CELLS["notice"]
    slab("notice",x+.001,y+.001,w-.002,h-.002,p["ochre"],.02,.005)
    slab("bar",x+.03,y+h-.12,w-.06,.07,p["black"],.0206,0)
    words("SPIKE YARD",x+.5,y+.36,.125,p["black"],.0206,.95)
    words("MIND THE GAP PLATES",x+.5,y+.19,.052,p["black"],.0206)
    words("LOAD 2 TONS",x+.5,y+.08,.052,p["black"],.0206)


def shoot(channel, samples, size):
    scene = bpy.context.scene
    for mat,maps,shader,out in BAKE.values():
        tree = mat.node_tree
        glow = tree.nodes.get("Glow") or tree.nodes.new("ShaderNodeEmission")
        glow.name = "Glow"
        if channel=="ao":
            near = tree.nodes.new("ShaderNodeAmbientOcclusion")
            near.inputs["Distance"].default_value,near.samples = .05,8
            maps["ao"] = near.outputs["AO"]
        if channel=="normal":
            half,push = (tree.nodes.new("ShaderNodeVectorMath") for i in range(2))
            half.operation = push.operation = "MULTIPLY_ADD"
            half.inputs[1].default_value = half.inputs[2].default_value = (.5,.5,.5)
            tree.links.new(shader.inputs["Normal"].links[0].from_socket,half.inputs[0])
            maps["normal"] = half.outputs[0]
        tree.links.new(maps[channel],glow.inputs[0])
        tree.links.new(glow.outputs[0],out.inputs[0])
    scene.cycles.samples = samples
    path = bpy.app.tempdir+channel+".exr"
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    image = bpy.data.images.load(path)
    image.colorspace_settings.name = "Non-Color"
    print("SHOT",channel,flush=True)
    return np.array(image.pixels[:],dtype=np.float32).reshape(size,size,4)[:,:,:3]


# Rot gathers along the cut edges, up from the foot and in a few broad blooms.
def decay(size):
    mask = np.zeros((size,size,1),np.float32)
    for k,name in enumerate(RIBBED):
        x,y,w,h = (round(v*size/SIDE) for v in CELLS[name])
        for j in range(0,h,4):
            for i in range(0,w,4):
                u,v = i/w,j/h
                bloom = noise.fractal(Vector((u*2.6+k*7,v*2.1,k*3.1)),1,2,4)
                foot = max(0,1-v*7)*.55+max(0,1-(1-v)*13)*.45
                mask[y+j:y+min(j+4,h),x+i:x+min(i+4,w)] = bloom*1.15+foot-.12
    return np.clip(mask*3.2,0,1)


def write(path, data, kind):
    size = data.shape[0]
    image = bpy.data.images.new(path.stem,size,size)
    image.colorspace_settings.name = "sRGB" if kind=="color" else "Non-Color"
    image.pixels = np.dstack((np.clip(data,0,1),np.ones((size,size),np.float32))).astype(np.float32).ravel()
    image.filepath_raw,image.file_format = str(path),"PNG"
    image.save()
    path.with_name(path.name+".import").write_text(IMPORT.format(normal=1 if kind=="normal" else 2))


def bake_trim(stem, size=2048):
    scene = bpy.context.scene
    board()
    eye = bpy.data.objects.new("Eye",bpy.data.cameras.new("Eye"))
    eye.data.type,eye.data.ortho_scale = "ORTHO",SIDE
    eye.location = (SIDE*.5,SIDE*.5,2)
    scene.collection.objects.link(eye)
    scene.camera = eye
    scene.render.engine = "CYCLES"
    scene.cycles.use_denoising = False
    scene.cycles.max_bounces = 0
    scene.render.resolution_x = scene.render.resolution_y = size
    scene.render.image_settings.file_format = "OPEN_EXR"
    scene.render.image_settings.color_depth = "16"
    def both():
        return shoot("color",8,size),np.dstack([shoot(name,count,size)[:,:,0] for name,count in (("ao",8),("rough",4),("metal",4))])
    color,orm = both()
    for ob in scene.objects:
        if ob.name.startswith("Sheet_"):
            ob.data.materials[0] = BAKE[ob.data.materials[0].name+"_old"][0]
    old_color,old_orm = both()
    rot = decay(size)
    color,orm = color+(old_color-color)*rot,orm+(old_orm-orm)*rot
    normal = shoot("normal",8,size)*2-1
    # The pieces carry real ribs, so the sheets keep only their dents and grain.
    slope = normal[:,:,:2]/np.maximum(normal[:,:,2:],.2)
    for name in RIBBED:
        x,y,w,h = (round(v*size/SIDE) for v in CELLS[name])
        cell = slope[y:y+h,x:x+w]
        cell -= np.median(cell,axis=0,keepdims=True)
    normal = np.dstack((slope,np.ones((size,size),np.float32)))
    normal /= np.linalg.norm(normal,axis=2,keepdims=True)
    stem.parent.mkdir(parents=True,exist_ok=True)
    srgb = np.where(color<=.0031308,color*12.92,1.055*np.power(np.maximum(color,1e-6),1/2.4)-.055)
    for name,data in (("color",srgb),("orm",orm),("normal",normal*.5+.5)):
        write(stem.with_name(stem.name+"_"+name+".png"),data,name)
