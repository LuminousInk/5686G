"""Paint for the armoured pickup: every texel is coloured from its place on the truck, so wear crosses seams."""
import math

import bpy
import numpy as np

import build_truck_kit as kit

# Linear colour, roughness, metal, rust appetite, mud appetite, kind.
COATS = {
    "Blue":((.055,.102,.138),.55,0,.42,1,"paint"),"Cream":((.400,.350,.250),.48,0,.36,1,"paint"),"Oxide":((.175,.050,.030),.62,0,.42,1,"paint"),
    "Yellow":((.400,.225,.035),.50,0,.45,1,"paint"),"Can":((.110,.024,.016),.50,0,.40,.8,"paint"),"Scrap":((.070,.060,.054),.62,.75,1.75,1,"steel"),
    "Galv":((.250,.255,.250),.50,.85,-.05,1,"steel"),"Dark":((.026,.025,.024),.52,.2,.12,1,"paint"),"Chrome":((.420,.410,.390),.30,1,-.40,.7,"steel"),
    "Gun":((.030,.031,.033),.42,.75,-.75,.3,"steel"),"Weld":((.115,.090,.075),.55,.75,.75,.6,"weld"),"Brass":((.420,.245,.075),.34,1,-3,.2,"steel"),
    "Rubber":((.016,.015,.014),.85,0,-9,1.1,"rubber"),"Tyre":((.017,.016,.015),.88,0,-9,1.25,"rubber"),"Black":((.018,.017,.016),.82,0,-9,1,"rubber"),
    "Canvas":((.210,.170,.095),.93,0,-9,.7,"cloth"),"Duffel":((.075,.082,.042),.93,0,-9,.7,"cloth"),"Vinyl":((.085,.038,.022),.60,0,-9,.6,"cloth"),
    "Rope":((.300,.215,.115),.95,0,-9,.7,"rope"),"Wood":((.170,.110,.062),.85,0,-9,.7,"wood"),"Lens":((.560,.530,.440),.14,0,-9,.55,"glass"),"Tail":((.230,.014,.010),.24,0,-9,.7,"glass")}
CRUST,EMBER,OCHRE,STEEL,DIRT,DUST = (np.array(c,np.float32) for c in ((.036,.017,.011),(.155,.054,.018),(.260,.120,.036),(.270,.255,.240),(.085,.060,.038),(.270,.200,.130)))


def clay(name):
    mat = bpy.data.materials.get(name)
    if not mat:
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        shader = mat.node_tree.nodes["Principled BSDF"]
        shader.inputs["Base Color"].default_value = (*COATS[name][0],1)
        shader.inputs["Roughness"].default_value = COATS[name][1]
    return mat


def hashed(i, j, k, seed):
    h = (i*374761393+j*668265263+k*1274126177+seed*974711)&0xffffffff
    h = ((h^(h>>13))*1274126177)&0xffffffff
    return ((h^(h>>16))&0xffff).astype(np.float32)/65535


def value_noise(p, seed):
    low = np.floor(p).astype(np.int64)
    f = (p-low).astype(np.float32)
    f = f*f*(3-2*f)
    out = np.zeros(len(p),np.float32)
    for a in (0,1):
        for b in (0,1):
            for c in (0,1):
                w = (f[:,0] if a else 1-f[:,0])*(f[:,1] if b else 1-f[:,1])*(f[:,2] if c else 1-f[:,2])
                out += w*hashed(low[:,0]+a,low[:,1]+b,low[:,2]+c,seed)
    return out


# Fractal noise as a z-score: mean 0, deviation about 1.
def fbm(p, scale, octaves=3, seed=0):
    p = p*np.array(scale,np.float32)
    total,size,power = 0,1.0,0.0
    for i in range(octaves):
        total = total+(value_noise(p*2**i+17.3*i,seed+i)-.5)*size
        power += size*size
        size *= .55
    return total/(.185*math.sqrt(power))


def step(x, low, high):
    t = np.clip((x-low)/(high-low),0,1)
    return t*t*(3-2*t)


def mix(a, b, t):
    return a+(b-a)*t[:,None]


# Rust water running from every fastener, thin and broken.
def runs(p, n, drips, streak):
    out = np.zeros(len(p),np.float32)
    if not len(drips):
        return out
    order = np.argsort(p[:,2])
    zs = p[order,2]
    steep = 1-np.abs(n[:,1])**2
    for x,y,z,r in drips:
        long = .10+r*13*(1+.6*math.sin(x*91+z*57+y*33))
        a,b = np.searchsorted(zs,(z-r*4,z+r*4))
        spot = order[a:b]
        d = p[spot]
        near = np.abs(d[:,0]-x)<(.05 if abs(x)>.5 else r*4)
        spot,d = spot[near],d[near]
        down = y-d[:,1]
        across = np.minimum(1e3,np.hypot(d[:,2]-z,(d[:,0]-x)*(.25 if abs(x)>.5 else 1)))
        trail = np.exp(-(across/(r*.62+.0018))**2)*np.where(down>0,np.exp(-down/long),0)*(.55+.45*np.clip(streak[spot],-1,1))
        halo = np.exp(-(np.hypot(across,down)/(r*1.9))**2)
        out[spot] = np.maximum(out[spot],np.maximum(trail*steep[spot],halo))
    return out


def slope(height, where, cover):
    # Height in metres to a tangent-space tilt, using the true size of a texel.
    tilt = []
    for axis in (1,0):
        dh = (np.roll(height,-1,axis)-np.roll(height,1,axis))
        gap = np.linalg.norm(np.roll(where,-1,axis)-np.roll(where,1,axis),axis=-1)
        fine = cover&np.roll(cover,1,axis)&np.roll(cover,-1,axis)
        usual = np.median(gap[fine])
        good = fine&(gap>usual*.25)&(gap<usual*4)
        tilt.append(np.where(good,-dh/np.maximum(gap,1e-6),0))
    return tilt


# Spread painted texels outward so mipmaps never pull in empty black.
def flood(data, cover):
    levels = [(np.where(cover[...,None],data,0),cover.astype(np.float32))]
    while levels[-1][1].shape[0]>4:
        c,w = levels[-1]
        w4 = w[::2,::2]+w[1::2,::2]+w[::2,1::2]+w[1::2,1::2]
        c4 = sum(c[i::2,j::2]*w[i::2,j::2,None] for i in (0,1) for j in (0,1))/np.maximum(w4,1e-6)[...,None]
        levels.append((c4,(w4>0).astype(np.float32)))
    c,w = levels[-1]
    c = np.where(w[...,None]>0,c,c[w>0].mean(0) if (w>0).any() else 0)
    for fine,keep in levels[-2::-1]:
        big = np.repeat(np.repeat(c,2,0),2,1)
        c = np.where(keep[...,None]>0,fine,big)
    return c


def paint(known, atlas, drips):
    cover = known["where"][...,3]>.5
    where = (known["where"][...,:3]-.5)*10
    # Back to game axes: X right, Y up, Z front.
    p = where[cover][:,(0,2,1)]*np.array((1,1,-1),np.float32)
    n = ((known["facing"][...,:3][cover]-.5)*2)[:,(0,2,1)]*np.array((1,1,-1),np.float32)
    far,near,flat = known["marks"][...,:3][cover].T
    tone = known["tag"][...,1][cover]
    kind = np.clip(np.round(known["tag"][...,0][cover]*32).astype(int),0,len(kit.PAINTS)-1)
    rows = [COATS[name] for name in kit.PAINTS]
    base = np.array([r[0] for r in rows],np.float32)[kind]
    rough,metal,thirst,muddy = (np.array([r[i] for r in rows],np.float32)[kind] for i in (1,2,3,4))
    kinds = np.array([r[5] for r in rows])[kind]
    is_ = lambda *names: np.isin(kinds,names)
    q = p+tone[:,None]*7
    broad,mid,small,fine = fbm(q,1.7,3,1),fbm(q,7,4,2),fbm(q,31,3,3),fbm(q,95,2,4)
    streak = fbm(q,(34,1.7,34),3,5)
    crease,closed = 1-near,1-far
    edge = step(1-flat,.012,.11)*step(near,.55,.85)
    up,low = np.clip(n[:,1],0,1),step(1.02-p[:,1],0,.62)
    if atlas=="wheel":
        low,thirst = low*.35,np.where(is_("paint"),thirst-.45,thirst)
    height = np.zeros(len(p),np.float32)
    wash = runs(p,n,drips,fbm(q,(60,4,60),2,9)) if atlas in ("body","gear") else np.zeros(len(p),np.float32)

    # Paint: chalked by the sun on top, thin and streaked down the sides.
    tint = 1+.10*broad+.07*mid+(tone-.5)*.22
    color = base*np.clip(tint,.45,1.7)[:,None]
    painted = is_("paint")
    chalk = np.clip(.17+.34*up+.10*broad,0,.62)*painted*(kind!=kit.PAINTS.index("Dark"))
    color = mix(color,color*.45+np.array((.200,.205,.200),np.float32),chalk)
    rough = rough+.22*chalk+.05*small
    grimy = step(streak+.5*mid,.55,2.2)*(1-up)*painted
    color = mix(color,color*np.array((.52,.44,.36),np.float32),grimy*.60)

    # Corrosion field: seams, sills, edges and bolt heads give way first.
    field = .62*broad+.62*mid+.36*small+.20*fine+thirst+.75*low+1.6*crease+.85*edge+1.25*wash+.35*closed
    bodywork = is_("paint","steel","weld")
    stain = step(field,.75,1.75)*bodywork
    oxide = step(field,1.55,1.80)*bodywork
    deep = step(field+.25*small,2.15,2.75)*bodywork
    shade = np.clip(.5+.26*small+.22*fine+.14*mid,0,1)
    rust = mix(np.broadcast_to(CRUST,p.shape),np.broadcast_to(EMBER,p.shape),shade)
    rust = mix(rust,np.broadcast_to(OCHRE,p.shape),step(fine+.7*small-.5*mid,1.3,2.6)*.6)
    rust = mix(rust,rust*.55,deep)
    color = mix(color,color*np.array((.82,.56,.38),np.float32)+np.array((.022,.007,.001),np.float32),stain*.62*painted)
    color = mix(color,rust,oxide*np.where(is_("steel"),.90,1))
    run = np.clip(wash*1.15,0,1)*bodywork
    color = mix(color,EMBER*.62,run*.72*(1-oxide))
    rough = rough+(.90-rough)*np.maximum(oxide,run*.5)
    metal = metal*(1-oxide*.86)
    height += oxide*(.00030*small+.00022*fine)-.00035*oxide*painted-.0004*deep
    # Bare bright metal where hands, boots and rocks keep rubbing it.
    bare = step(edge+.13*small+.10*fine-.45*crease-.30*oxide*(p[:,1]<1.1),.62,.95)*bodywork
    chip = step(small+.8*fine+.6*mid,2.75,3.2)*painted
    bare = np.maximum(bare*.85,chip*.5)
    color = mix(color,STEEL*np.clip(.72+.16*fine,.35,1.1)[:,None],bare)
    rough = rough+(.38-rough)*bare
    metal = metal+(1-metal)*bare
    height -= .00022*bare*painted

    soft = is_("cloth")
    if soft.any():
        folds = np.abs(fbm(q,(9,15,5),3,11))
        pinch = np.exp(-folds*3.2)
        color = np.where(soft[:,None],color*(1-.42*pinch+.10*up)[:,None]*np.clip(1+.14*small,.5,1.5)[:,None],color)
        color = mix(color,color*.6+np.array((.105,.085,.055),np.float32),soft*np.clip(.25*up+.2*mid,0,.6))
        height += soft*(-.0026*pinch+.0006*small)
    twine = is_("rope")
    if twine.any():
        lay = np.sin((p[:,0]*1.9+p[:,1]*.8+p[:,2]*1.3)*math.tau/.026)
        color = np.where(twine[:,None],color*(.80+.26*lay+.10*fine)[:,None],color)
        height += twine*.0011*lay
    boards = is_("wood")
    if boards.any():
        fibre = fbm(q,(70,70,3.5),4,12)
        color = np.where(boards[:,None],color*np.clip(1+.30*fibre,.25,1.8)[:,None],color)
        color = mix(color,np.broadcast_to(np.array((.200,.180,.155),np.float32),p.shape),boards*np.clip(.30+.25*mid,0,.7))
        height += boards*.0006*fibre
    bead = is_("weld")
    height += bead*.0008*np.sin((p[:,0]+p[:,1]+p[:,2])*math.tau/.013)
    lit = is_("glass")
    if lit.any():
        flute = np.sin(p[:,0]*math.tau/.017)
        color = np.where(lit[:,None],color*(.93+.10*flute)[:,None],color)
        height += lit*.0005*flute
        color = mix(color,np.broadcast_to(DUST*.8,p.shape),lit*np.clip(.18+.20*mid+.35*crease,0,.7))
        rough = rough+lit*np.clip(.10+.12*mid,0,.4)
    if atlas=="wheel":
        r = np.hypot(p[:,1],p[:,2])
        wall = is_("rubber")*(np.abs(p[:,0])>.13)*(r<.437)
        height += wall*(.0014*np.exp(-((r-.292)/.004)**2)+.0014*np.exp(-((r-.355)/.003)**2)+.0010*np.exp(-((r-.409)/.004)**2)+.0004*np.sin(np.arctan2(p[:,1],p[:,2])*240)*(np.abs(r-.323)<.024))
        color = mix(color,color*2.0,wall*.35*np.clip(.5+.5*mid,0,1))
    # Hammer marks and tired sheet show in reflections; heavy scrap is flame cut and pitted.
    sheet = is_("paint","steel")*(kind!=kit.PAINTS.index("Gun"))*(kind!=kit.PAINTS.index("Chrome"))
    height += sheet*(.0011*fbm(q,5.5,2,21)+.00012*small)

    # Damp dirt in the corners, dust on ledges, dried mud thrown up from the wheels.
    dark = np.clip(1.25*crease-.12+.10*mid,0,1)*np.clip(muddy,0,1)
    color = mix(color,DIRT*.55,dark*.74)
    fall = step(up,.30,.95)*np.clip(.42+.26*broad+.18*mid,0,.85)*np.clip(muddy,0,1)*np.where(far<.35,.5,1)
    color = mix(color,np.broadcast_to(DUST,p.shape),fall*.44)
    if atlas=="wheel":
        splash = np.clip(.36+.20*mid+.11*small+.55*crease-.45*edge,0,.90)*muddy*np.where(is_("rubber"),.52,.55)
    else:
        behind = np.exp(-((p[:,2]-1.02)/.22)**2)+np.exp(-((p[:,2]+2.35)/.25)**2)
        splash = step((.86-p[:,1])/.42+.24*mid+.16*small+.30*behind*(np.abs(p[:,0])>.8),-.05,1.15)*muddy*.86
    clod = step(small+.6*mid,-.2,1.0)
    color = mix(color,mix(np.broadcast_to(DUST*.86,p.shape),np.broadcast_to(DIRT*1.5,p.shape),clod*.7),splash)
    height += .0011*splash*(.5+.35*small)
    cake = np.maximum(splash,np.maximum(dark*.8,fall*.6))
    rough = np.clip(rough+(.93-rough)*cake,.10,.98)
    metal = np.clip(metal*(1-np.maximum(splash,dark)*.92)*(1-fall*.5),0,1)
    color = np.clip(color*(1-.35*closed*closed)[:,None],.002,.92)

    full = lambda values,wide: np.zeros((*cover.shape,wide) if wide>1 else cover.shape,np.float32)
    picture = full(0,3)
    picture[cover] = np.where(color<=.0031308,color*12.92,1.055*np.power(color,1/2.4)-.055)
    orm = full(0,3)
    orm[cover] = np.stack((np.clip(far*.85+near*.15,0,1),rough,metal),1)
    bump = full(0,1)
    bump[cover] = height
    tx,ty = slope(bump,where,cover)
    normal = known["normal"][...,:3]*2-1
    normal[...,0] += tx
    normal[...,1] += ty
    normal /= np.maximum(np.linalg.norm(normal,axis=-1,keepdims=True),1e-6)
    return {"color":flood(picture,cover),"orm":flood(orm,cover),"normal":flood(normal*.5+.5,cover)}
