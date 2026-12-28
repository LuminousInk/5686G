"""Build the Signalman, an original railway maintenance robot, with its clips. Run: blender -b -P make_signalman.py -- out.glb"""
import bpy, math, sys
from mathutils import Vector
out = sys.argv[sys.argv.index("--")+1]
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = 30

def paint(name, color, metal, rough, glow=0):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color,1); b.inputs["Metallic"].default_value = metal; b.inputs["Roughness"].default_value = rough
    if glow: b.inputs["Emission Color"].default_value = (*color,1); b.inputs["Emission Strength"].default_value = glow
    return m
GREEN = paint("coach_green",(.055,.105,.07),.25,.62); RUST = paint("rust",(.2,.075,.03),.35,.85); STEEL = paint("steel",(.27,.26,.24),.85,.42)
DARK = paint("soot",(.03,.028,.026),.5,.7); CREAM = paint("cream",(.52,.42,.25),.1,.7); RED = paint("lens_red",(1,.06,.02),0,.3,5); AMBER = paint("lens_amber",(1,.42,.05),0,.3,3)

def pivot(name, at, parent=None):
    e = bpy.data.objects.new(name,None); scene.collection.objects.link(e); e.parent = parent
    e.location = Vector(at)-(world[parent] if parent else Vector()); world[e] = Vector(at); return e
world = {}
def done(o, mat, parent, bevel):
    o.data.materials.append(mat)
    if bevel:
        m = o.modifiers.new("b","BEVEL"); m.width = bevel; m.segments = 2; m.limit_method = "ANGLE"
    o.data.shade_smooth(); n = o.modifiers.new("n","WEIGHTED_NORMAL"); n.keep_sharp = True
    o.location -= world[parent]; o.parent = parent; return o
def box(size, at, mat, parent, turn=(0,0,0), bevel=.012):
    bpy.ops.mesh.primitive_cube_add(size=1,location=at,rotation=turn); o = bpy.context.object; o.scale = size
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True); return done(o,mat,parent,bevel)
def rod(r, length, at, mat, parent, turn=(0,0,0), sides=20, r2=None, bevel=.01):
    bpy.ops.mesh.primitive_cone_add(vertices=sides,radius1=r,radius2=r if r2 is None else r2,depth=length,location=at,rotation=turn); return done(bpy.context.object,mat,parent,bevel)
def bar(a, b, r, mat, parent, sides=12):
    a, b = Vector(a), Vector(b); d = b-a; o = rod(r,d.length,(a+b)/2,mat,parent,d.to_track_quat("Z","Y").to_euler(),sides); return o
X = (0,math.pi/2,0); Y = (math.pi/2,0,0)

# Faces -Y here, which leaves Blender as +Z. A boiler lying along its length on three legs.
root = pivot("Signalman",(0,0,0)); body = pivot("Hull",(0,0,.98),root)
rod(.36,.8,(0,0,1.0),GREEN,body,Y,28,bevel=.03)
for y in (-.36,-.12,.12,.36): rod(.374,.045,(0,y,1.0),RUST if abs(y)>.3 else STEEL,body,Y,28)
rod(.27,.07,(0,-.43,1.0),STEEL,body,Y,24); rod(.2,.05,(0,-.47,1.0),DARK,body,Y,24)
for i in range(10):
    a = i*math.tau/10; rod(.017,.03,(.235*math.cos(a),-.475,1.0+.235*math.sin(a)),RUST,body,Y,8,bevel=0)
box((.36,.5,.09),(0,.02,1.38),CREAM,body); box((.2,.3,.05),(0,.02,1.44),RUST,body)
for x in (-.36,.36): box((.07,.42,.24),(x,.08,1.0),RUST,body); box((.02,.34,.05),(x*1.12,.08,1.04),CREAM,body)
rod(.055,.34,(.17,.3,1.45),DARK,body,sides=16); rod(.08,.05,(.17,.3,1.62),STEEL,body,sides=16)
bar((-.2,.38,1.28),(-.34,.34,.86),.022,STEEL,body); bar((.2,-.3,1.33),(.38,.12,1.12),.018,STEEL,body)
# Signal-lamp head on a short mast.
head = pivot("Mast",(0,-.2,1.42),body)
rod(.045,.3,(0,-.2,1.52),STEEL,head); box((.34,.16,.44),(0,-.22,1.84),DARK,head,bevel=.035)
for z,m,r in ((1.94,RED,.075),(1.75,AMBER,.055)):
    rod(r+.022,.05,(0,-.31,z),STEEL,head,Y,20); rod(r,.03,(0,-.335,z),m,head,Y,20); box((r*2.6,.13,.018),(0,-.37,z+r+.03),RUST,head,(.18,0,0),.004)
box((.4,.2,.03),(0,-.22,2.075),RUST,head)
for x in (-.2,.2): rod(.03,.09,(x,-.2,1.86),CREAM,head,X,12)
# Rivet gun on the right, a pry claw on the left.
arm = pivot("Gun",(-.44,-.02,1.12),body)
rod(.09,.14,(-.45,-.02,1.12),STEEL,arm,X); box((.13,.44,.17),(-.52,-.2,1.08),GREEN,arm); rod(.055,.34,(-.52,-.56,1.09),STEEL,arm,Y); rod(.075,.07,(-.52,-.72,1.09),DARK,arm,Y); rod(.1,.1,(-.52,-.16,.95),RUST,arm,sides=18)
claw = pivot("Claw",(.44,-.02,1.12),body)
rod(.08,.12,(.45,-.02,1.12),STEEL,claw,X); bar((.5,-.02,1.12),(.54,-.26,.88),.045,GREEN,claw); bar((.54,-.26,.88),(.5,-.56,.98),.035,STEEL,claw)
for s in (-1,1): bar((.5,-.54,.98),(.5+s*.07,-.74,1.0+s*.03),.017,RUST,claw)
# Three legs, one behind.
legs = []
for i,a in enumerate((math.radians(-140),math.radians(-40),math.radians(90))):
    c, s = math.cos(a), math.sin(a); at = lambda r,z: (c*r,s*r,z)
    hip = pivot("Hip%d"%i,at(.28,.86),body); rod(.095,.13,at(.28,.86),STEEL,hip,X)
    bar(at(.28,.86),at(.62,.8),.06,GREEN,hip); bar(at(.3,.98),at(.56,.86),.024,STEEL,hip)
    knee = pivot("Knee%d"%i,at(.62,.8),hip); rod(.08,.14,at(.62,.8),RUST,knee,(math.pi/2,0,a),16)
    bar(at(.62,.8),at(.7,.36),.058,GREEN,knee); bar(at(.69,.42),at(.72,.09),.034,STEEL,knee); rod(.12,.07,at(.72,.035),DARK,knee,sides=16,r2=.08); legs.append((hip,knee,a))

moving = [body,head,arm,claw]+[p for h,k,_ in legs for p in (h,k)]
rest = {o:(o.location.copy(),o.rotation_euler.copy()) for o in moving}
def clip(name, length, pose, step=2):
    for o in moving:
        o.animation_data_create(); o.animation_data.action = None
    for f in range(0,length+1,step):
        for o in moving: o.location, o.rotation_euler = rest[o][0].copy(), rest[o][1].copy()
        pose(f/length)
        for o in moving: o.keyframe_insert("location",frame=f); o.keyframe_insert("rotation_euler",frame=f)
    for o in moving:
        t = o.animation_data.nla_tracks.new(); t.name = name; t.strips.new(name,0,o.animation_data.action); o.animation_data.action = None
def lift(hip, knee, a, swing, up):
    # Swing about the upright, raise about the axis across the leg.
    hip.rotation_euler = (math.sin(a)*up,-math.cos(a)*up,swing); knee.rotation_euler = (-math.sin(a)*up*1.1,math.cos(a)*up*1.1,0)
wave = lambda t,p=0: math.sin(math.tau*(t+p))
def idle(t):
    body.location.z += .012*wave(t); head.rotation_euler.z = .35*wave(t); claw.rotation_euler.x = .06*wave(t,.3)
def run(t):
    body.location.z += .03*wave(t*3); body.rotation_euler = (.03*wave(t),.045*wave(t,.25),0); head.rotation_euler.z = -.06*wave(t)
    for i,(h,k,a) in enumerate(legs): lift(h,k,a,.34*wave(t,i/3)*(-1 if i==0 else 1),.42*max(0,wave(t,i/3+.25)))
def attack(t):
    k = math.exp(-t*7); arm.location.y += .13*k; arm.rotation_euler.x = -.12*k; body.rotation_euler.x = -.05*k; head.rotation_euler.x = -.06*k
def stagger(t):
    k = math.sin(math.pi*t)*(1-t*.4); body.rotation_euler = (-.22*k,.14*k,0); head.rotation_euler.z = .7*k; claw.rotation_euler.x = -.5*k
def die(t):
    k = min(1,t*1.35)**2; body.location.z -= .5*k; body.rotation_euler = (.32*k,-.2*k,0); head.rotation_euler = (.7*min(1,t*1.1)**3,.25*k,0); arm.rotation_euler.x = .7*k; claw.rotation_euler.x = .5*k
    for h,kn,a in legs: lift(h,kn,a,0,.62*k); kn.rotation_euler = (math.sin(a)*.5*k,-math.cos(a)*.5*k,0)
clip("idle",90,idle,6); clip("run",24,run); clip("attack",14,attack); clip("stagger",16,stagger); clip("die",30,die)
for o in moving: o.location, o.rotation_euler = rest[o]
bpy.ops.export_scene.gltf(filepath=out,export_format="GLB",export_apply=True,export_animations=True,export_animation_mode="NLA_TRACKS",export_yup=True)
deps = bpy.context.evaluated_depsgraph_get(); print("TRIS",sum(sum(len(p.vertices)-2 for p in o.evaluated_get(deps).data.polygons) for o in scene.objects if o.type=="MESH"))
