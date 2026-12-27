extends RefCounted

# Breakers' yard to the west of the highway. The bridge crane spans the
# furnace hall. Its jib stays well above the northern main line.
const RUST := "924733"
const METAL := "584846"
const GREY := "807971"
const YELLOW := "c48632"
const IVORY := "bfad8c"
const BLUE := "2b575c"
const TAR := "262622"
var site
var art
var rig
var district
var rng := RandomNumberGenerator.new()


func ground(x: float,z: float) -> Vector3:
	return site.location(x,z)


func build(block) -> void:
	district = block
	site = block.site
	art = block.art
	rig = block.rig
	rng.seed = 302709
	var stack := chimney(ground(-85.,-76.),68.,false)
	var stump := chimney(ground(-102.,-76.),39.,true)
	var lift := crane(ground(-81.,-11.))
	var smelter := hall()
	rig.cable(lift,smelter,7.5,.178)
	rig.cable(stump-Vector3.UP*3.,stack-Vector3.UP*11.,3.,.156)
	rig.cable(stump-Vector3.UP*6.,smelter,3.7,.132)
	district.warehouse(ground(-129.,-61.),24.,19.,11.2,BLUE,3)
	district.warehouse(ground(-51.,-83.),34.,14.,15.7,METAL,1)
	district.warehouse(ground(-47.,-30.),19.,23.,6.2,RUST,2)
	var intake := ground(-35.,-59.)
	for j in 3:
		rig.cistern(ground(-31.-j*12.,-57.),4.56,7.61+j*3.2,j)
	rig.conduit(intake,ground(-82.,-57.),8.31,1.41)
	stockpile()
	screen()


func hall() -> Vector3:
	var p := ground(-92.,-46.)
	var roof := p+Vector3.UP*19.3
	rig.base(p+Vector3.UP*.56,Vector3(41.,4.51,27.),METAL)
	# One gable has fallen into the casting pit.
	for j in 9:
		var d := j*4.8-19.2
		var tall := 19. if j!=2 else 10.28
		for s: float in [-1.,1.]:
			var pad := p+Vector3(d,0.,s*12.)
			var top := pad+Vector3.UP*tall
			rig.bar(pad,top,.61,METAL)
			rig.bar(pad+Vector3.UP*7.,top-Vector3.BACK*4.2*s,.48,RUST)
			rig.bar(top,p+Vector3(d,tall+5.4,0.),.77,METAL)
			if j<8 and j!=2:
				var cladding := pad+Vector3(2.4,8.9,.12*s)
				rig.base(cladding,Vector3(4.64,13.65,.51),BLUE if j%3 else RUST,"steel")
				for k in 5:
					art.place("steel",cladding+Vector3(k-2.,0.,.27*s),Vector3(.095,13.37,.131),METAL)
				rig.bar(top-Vector3.UP*.97,top+Vector3(4.8,-.97,0.),.55,IVORY)
			if j in [0,3,4,6,7] or (j in [1,5] and s<0):
				var mat := METAL if j%2 else RUST
				var slab := top+Vector3(2.4,2.8,-s*6.)
				var b := Basis(Vector3.RIGHT,.418*s)
				art.place("steel",slab,Vector3(4.86,.29,13.9),mat,b)
				for k in 7:
					art.place("steel",slab+Vector3((k-3)*.69,.18,0.),Vector3(.083,.12,13.88),GREY,b)
		rig.bar(p+Vector3(d,tall,-12),p+Vector3(d,tall,12),.47,METAL)
	for j in 4:
		var pt := p+Vector3(-13.+j*7.1,2.8,-4.)
		rig.bar(pt,pt+Vector3.UP*6.,4.2,TAR,"patinated")
		rig.bar(pt+Vector3.UP*6.,pt+Vector3.UP*6.18,3.84,"ff8e46","lamp")
		if j%2:
			rig.plume(pt+Vector3.UP*6.,32.,false)
	return roof+Vector3(-15.,5.2,0.)


func chimney(p: Vector3,h: float,shattered: bool) -> Vector3:
	var foot := p+Vector3.UP*2.2
	rig.base(foot,Vector3(8.5,10.4,8.5),METAL)
	var top := foot+Vector3.UP*h
	for j in 12:
		var a := foot.lerp(top,j/12.)
		var b := foot.lerp(top,(j+1.)/12.)
		var r := 8.2-.352*j
		rig.bar(a,b,r,RUST if j<9 or j%2 else IVORY,"patinated")
		rig.bar(b,b+Vector3.UP*.41,r+.32,METAL,"patinated")
		if j in [4,8,10]:
			rig.bar(b-Vector3.UP*.34,b+Vector3.UP*.19,r+2.2,GREY,"patinated")
			for t in 14:
				var v := Vector3.RIGHT.rotated(Vector3.UP,t*TAU/14.)*(r*.5+1.03)
				var w := v.rotated(Vector3.UP,TAU/14.)
				rig.bar(b+v,b+v+Vector3.UP*1.68,.17,METAL)
				rig.bar(b+v+Vector3.UP*1.67,b+w+Vector3.UP*1.67,.131,METAL)
		if j>2:
			rig.bar(a+Vector3.RIGHT*(r*.5+.5),b+Vector3.RIGHT*(r*.5+.32),.27,YELLOW)
	if shattered:
		for j in 14:
			var dir := Basis(Vector3.UP,j*TAU/14.)
			var at := top+dir.x*1.79
			rig.bar(at,at+Vector3.UP*rng.randf_range(.8,4.69)+dir.x*.68,.45,RUST)
	else:
		rig.plume(top,55.,false)
		art.place("beacon",top+Vector3.RIGHT*2.12,Vector3.ONE*.76,"ff381b")
	return top


func crane(p: Vector3) -> Vector3:
	var head := p+Vector3.UP*29.
	var peak := head+Vector3.UP*9.17
	for i in 4:
		var turn := Basis(Vector3.UP,i*PI*.5)
		var a := turn*Vector3(1.,0.,1.)
		var b := turn*Vector3(-1.,0.,1.)
		rig.base(p+a*4.32,Vector3(2.27,4.7,2.27),GREY)
		for j in 6:
			var c := p.lerp(head,j/6.)
			var d := p.lerp(head,(j+1)/6.)
			var low := 4.32-.47*j
			var high := low-.47
			rig.bar(c+a*low,d+a*high,.63,YELLOW)
			rig.bar(c+a*low,d+b*high,.26,METAL)
			rig.bar(c+b*low,d+a*high,.22,METAL)
			rig.bar(c+a*low,c+b*low,.37,RUST)
		rig.bar(head+a*2.,peak,.4,YELLOW)
	rig.base(head,Vector3(8.44,1.18,7.8),RUST,"steel")
	rig.base(head+Vector3(2.63,2.31,1.03),Vector3(3.4,3.99,4.13),YELLOW,"steel")
	art.place("steel",head+Vector3(4.38,3.,1.),Vector3(.17,1.22,3.69),TAR)
	var direction := Vector3(.43,.069,.9).normalized()
	var across := direction.cross(Vector3.UP).normalized()
	for j in range(-4,13):
		var a := head+direction*(j*3.15)
		var b := head+direction*((j+1)*3.15)
		for s: float in [-1.,1.]:
			var side := across*s*1.67
			var lift := Vector3.UP*2.51
			rig.bar(a+side,b+side,.44,YELLOW)
			rig.bar(a+side+lift,b+side+lift,.36,YELLOW)
			rig.bar(a+side,b+side+lift,.215,METAL)
			rig.bar(a+side+lift,b+side,.19,RUST)
			rig.bar(a+side,a-side,.24,METAL)
	var end := head+direction*40.95
	var counter := head-direction*12.4
	rig.base(counter,Vector3(6.,5.,4.),GREY)
	rig.cable(peak,counter+Vector3.UP*2.4,.84,.21)
	rig.cable(peak,end+Vector3.UP*2.5,1.45,.22)
	rig.cable(peak,head+direction*23.+Vector3.UP*2.5,.75,.21)
	for s: float in [-1.,1.]:
		rig.bar(end+across*s,end+across*s-Vector3.UP*14.,.16,METAL)
	rig.bar(end-Vector3.UP*14.,end-Vector3.UP*15.46,3.24,YELLOW,"patinated")
	return peak


func stockpile() -> void:
	# Leave the approach to the freight rails open.
	for j in 30:
		if rng.randf()<.25:
			continue
		var x := -139.+(j%6)*9.
		var z := -13.+(j/6)*5.8
		var base := ground(x,z)
		var levels := rng.randi_range(1,3)
		for k in levels:
			var pt := base+Vector3(rng.randf_range(-.42,.42),1.15+k*2.58,0.)
			var hue: String = [RUST,METAL,IVORY,BLUE,YELLOW][(j+k*2)%5]
			rig.base(pt,Vector3(7.86,2.52,3.13),hue,"steel")
			for n in 9:
				art.place("steel",pt+Vector3(-3.6+n*.9,0.,-1.58),Vector3(.108,2.47,.18),METAL)


func screen() -> void:
	var last := Vector3.INF
	for j in 4:
		var at := ground(35.+j*34.,-97.)
		var top: Vector3 = district.scaffold(at,16.+3.5*sin(j*1.62),RUST,j%2==1)
		if last.is_finite():
			rig.cable(last,top,3.84,.114)
			rig.cable(last-Vector3.UP*.91,top-Vector3.UP*.91,5.1,.091)
		last = top
	# An old fuel manifold parallels the rampart.
	rig.conduit(ground(36.,-103.),ground(105.,-103.),4.8,1.32)
