extends "res://world/towns/fittings.gd"

const TYPES := ["cooling_tower","containment_dome"]
const GREY := "a29580"
const CHALK := "c8b591"
const FLINT := "625b50"
const VERMILION := "a8412a"


func build(kit,kind: String,size: Vector3) -> void:
	start(kit,size)
	if kind=="cooling_tower":
		stack()
	else:
		block()


# The same shell is instanced at both units. The flared thin lip is open
# to the sky so an overhead camera can see down to the cooling vanes.
static func radius(t: float) -> float:
	var u := t-.63
	return 15.88+12.67*u*u


static func profile() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: int in [1,-1]:
		var first := 0 if side==1 else 1
		var indices := [0,-58,-1,0,-57,-58]
		if side<0:
			indices.reverse()
		for i in 21:
			var t := i/20.
			var r := radius(t)-.38*first
			for j in 57:
				var angle := TAU*j/56.
				var out := Vector3(sin(angle),0,cos(angle))
				var n := out-Vector3.UP*(25.34*(t-.63)/51.7)
				st.set_normal(n.normalized()*side)
				st.set_uv(Vector2(j/56.,t))
				st.add_vertex(out*r+Vector3.UP*(6.7+51.7*t))
				if i==0 or j==0:
					continue
				var p := first*(57*21)+i*57+j
				for shift: int in indices:
					st.add_index(p+shift)
	return st.commit()


func stack() -> void:
	box(0,0,0,1,1,1,CHALK,"cooler_shell")
	box(0,1.34,0,44.98,7.21,44.98,FLINT,"patinated")
	box(0,6.38,0,41.67,1.11,41.67,BLACK,"drum")
	box(0,5.04,0,42.23,1.65,42.23,IRON,"drum")
	# The structure in Worksites carries the external braces, top rail,
	# obstruction lights and the plume. Meet them at the upper apron.
	for j in 40:
		var a := Basis(Vector3.UP,TAU*j/40.)
		var b := Basis(Vector3.UP,TAU*(j+1)/40.)
		var c := Basis(Vector3.UP,TAU*(j+.5)/40.)
		var base := a.z*22.53+Vector3.DOWN*1.3
		var top := c.z*20.91+Vector3.UP*6.8
		beam(base,top,.5,CHALK,"stone")
		beam(b.z*22.53+Vector3.DOWN*1.3,top,.53,GREY,"stone")
		for i in 5:
			var h := 1.25+.91*i
			k.place("steel",Vector3.UP*h+c.z*(22.54-i*.22),Vector3(3.68,.54,.22),IRON,c*Basis(Vector3.RIGHT,-.38))
		for h in [6.52,7.02,54.97,55.69,57.63,58.34]:
			var r := radius((h-6.7)/51.7)
			var tone := VERMILION if h>54. and h<58. else FLINT
			var height := .86 if h>54. and h<58. else .46
			k.place("steel",c.z*r+Vector3.UP*h,Vector3(r*.159,height,.62),tone,c)
		# Spaced ribs and mismatched repair courses give the shell scale.
		for i in 7:
			var t := i/7.
			var u := (i+1.)/7.
			var p := a.z*(radius(t)+.015)+Vector3.UP*(6.7+51.7*t)
			var q := a.z*(radius(u)+.015)+Vector3.UP*(6.7+51.7*u)
			if (j+number)%3==1:
				beam(p,q,.125,GREY,"stone")
			if rng.randf()<.044:
				k.place("stone",p.lerp(q,.5)-a.z*.057,Vector3(1.85,6.79,.18),GREY,
					a*Basis(Vector3.RIGHT,atan2(radius(u)-radius(t),7.39)))
	var code := "01" if number==0 else "02"
	var p := Vector3(0,26.56,16.86)
	box(p.x,p.y,p.z,9.34,8.29,.43,FLINT,"stone",Basis(Vector3.RIGHT,-.119))
	label(p+Vector3(0,.1,.45),6.98,code)
	for i in range(-7,8):
		var span := sqrt(19.9*19.9-i*i*5.9)
		beam(Vector3(i*2.4,7.26,-span),Vector3(i*2.4,7.26,span),.54,STEEL)


func block() -> void:
	# Keep the equipment hatch and control deck within the original site.
	var code := "A" if number==1 else "B"
	box(0,4.44,0,32.,16.,36.,GREY,"drum")
	box(0,12.33,0,32.16,12.53,36.1,CHALK,"calotte")
	for h in [1.27,7.1,10.51,11.26,12.49]:
		box(0,h,0,32.52,.38,36.62,VERMILION if h>=10. else IRON,"patinated")
	for i in 32:
		var axis := Basis(Vector3.UP,i*TAU/32.)
		var p := axis.z*Vector3(16.,0,18.)
		var q := axis.z.rotated(Vector3.UP,TAU/32.)*Vector3(16.,0,18.)
		k.place("stone",p+Vector3.UP*5.71,Vector3(.28,13.69,.51),CHALK,axis)
		var slope := Basis(Vector3.UP,(i+.5)*TAU/32.)
		var mid := (p+q)*.5
		k.place("steel",mid+Vector3.UP*8.78,Vector3(2.97,2.69,.31),IRON,slope)
		for j in 4:
			k.place("steel",mid+Vector3.UP*(8.01+j*.47)+slope.z*.21,
				Vector3(2.67,.18,.22),STEEL,slope*Basis(Vector3.RIGHT,-.45))
		beam(p+Vector3.UP*12.81,q+Vector3.UP*12.81,.21,IRON)
		beam(p+Vector3.UP*13.68,q+Vector3.UP*13.68,.082,RUST)
		beam(p+Vector3.UP*12.61,p+Vector3.UP*13.69,.084,RUST)
		if i%2:
			var a := p+Vector3.UP*12.54
			for j in range(1,11):
				var t := j*PI/20.
				var b := p*1.013*cos(t)+Vector3.UP*(12.36+12.57*sin(t))
				beam(a,b,.16,GREY,"stone")
				a = b
			k.place("steel",p+Vector3.UP*3.,Vector3(.52,6.66,.87),FLINT,axis)
	box(0,25.,0,4.29,.65,4.29,IRON,"patinated")
	box(0,26.41,0,.18,3.6,.18,STEEL,"patinated")
	box(0,28.25,0,.27,.49,.27,RED,"beacon")
	box(0,3.41,17.26,10.02,8.56,1.8,FLINT,"steel")
	box(0,7.46,17.21,11.01,1.67,2.41,VERMILION,"steel")
	label(Vector3(0,7.52,18.55),1.11,"UNIT   "+code+"     /     ACCESS")
	shutter(Vector3(0,.12,18.21),6.41,5.78,STEEL,.16)
	for side: int in [-1,1]:
		var x := side*4.46
		for j in 9:
			box(x,.68+j*.58,18.21,.79,.27,.22,GOLD,"steel",Basis(Vector3.BACK,side*.53))
		var tip := Vector3(x,11.67,17.52)
		beam(tip,Vector3(x,7.03,17.52),.57,RUST,"patinated")
		beam(tip,tip+Vector3.UP*.93-Vector3.BACK*2.,.57,RUST,"patinated")


# Dress the two existing service huts. The overhead condensate pipes cross
# the service aisle at truck clearance and meet the two gatehouse roofs.
func intakes(site) -> void:
	k = site.kit
	var a: Vector3 = site.location(-42.,-21.)
	var b: Vector3 = site.location(34.,-21.)
	for i in 2:
		var p := b if i else a
		k.place("steel",p+Vector3(0,3.94,3.96),Vector3(15.61,.57,.23),VERMILION)
		shutter(p+Vector3(-4.22,.08,3.89),3.38,2.78,BLUE)
		label(p+Vector3(1.78,3.93,4.12),.41,("A" if i==0 else "B")+"     /     WATER INTAKE")
		for j in 7:
			var q := p+Vector3(-1.46+j*1.32,2.41,3.85)
			k.place("stone",q,Vector3(1.19,1.41,.17),GLASS)
			k.place("steel",q+Vector3.BACK*.09,Vector3(.097,1.44,.079),STEEL)
			k.place("steel",q+Vector3.BACK*.09,Vector3(1.29,.092,.083),STEEL)
		for side: int in [-1,1]:
			var q := p+Vector3(side*7.37,0.,3.97)
			beam(q-Vector3.UP*.53,q+Vector3.UP*4.26,.23,IRON)
			k.place("lamp",q+Vector3.UP*3.53,Vector3(.66,.19,.67),LAMP)
			cooler(p+Vector3(side*5.23,4.52,-1.71),1.48)
			guard(p+Vector3(-7.6,4.59,side*3.83),p+Vector3(7.6,4.59,side*3.83),6)
		var pole := p+Vector3(-6.39,4.33,1.12)
		beam(pole,pole+Vector3.UP*8.6,.22,IRON,"patinated")
		for j in 5:
			k.place("steel",pole+Vector3.UP*(5.51+j*.71),Vector3(2.49-.31*j,.11,.28),STEEL)
		k.place("beacon",pole+Vector3.UP*8.84,Vector3(.34,.52,.34),RED)
	for i in 3:
		var up := Vector3(0,8.42,i-1.1)
		beam(a+up,b+up,.79 if i!=1 else .51,FLINT if i else RUST,"patinated")
		for p: Vector3 in [a,b]:
			beam(p+Vector3.UP*4.46+Vector3.BACK*up.z,p+up,.73,IRON,"patinated")
	for i in range(0,11):
		var p := a.lerp(b,i/10.)
		var bottom := p+Vector3.UP*7.77
		beam(bottom+Vector3.FORWARD*2.13,bottom+Vector3.BACK*2.13,.24,RUST)
		for side: int in [-1,1]:
			var h := p+Vector3(0,7.86,side*1.79)
			beam(h,h+Vector3.UP*2.34,.14,STEEL)
			if i in [1,3,7,9]:
				beam(h,h-Vector3.UP*10.53,.36,RUST)
				beam(h-Vector3.UP*1.19,h+Vector3.RIGHT*1.81,.23,IRON)
				beam(h-Vector3.UP*1.19,h-Vector3.RIGHT*1.81,.23,IRON)
	for side: int in [-1,1]:
		var offset := Vector3(0,7.88,side*1.81)
		gantry(a+offset,b+offset,2.22,36,.21,IRON)
		wire(a+offset+Vector3.UP*2.,b+offset+Vector3.UP*2.,2.41,.126)
