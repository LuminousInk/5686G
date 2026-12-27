extends RefCounted

# Broken downtown expressway, in metres from the Dealey travel marker.
# Leave open spans over both the north rail line and the I-35 turnaround.
const PALE := "b7ab96"
const GREY := "94877a"
const TAR := "463f3b"
const IRON := "5e392d"
const RUST := "9a4927"
const OCHRE := "e7ac40"
var site
var art
var rig
var hull := StaticBody3D.new()
var rng := RandomNumberGenerator.new()
var car := preload("res://world/salvage.gd").new()


func build(layout) -> void:
	site = layout
	art = site.kit
	rig = preload("res://world/worksites.gd").new()
	rig.kit = art
	rig.layout = site
	rng.seed = 74123
	hull.name = "BrokenLoop"
	site.root.add_child(hull)
	for x in range(-168,109,6):
		if x in [-162,-156,-150,84,90,96]:
			continue
		slab(x)
	for x in [-168,-132,-84,-60,-36,-12,60,78,108]:
		pier(x)
	for x in [-144.,78.,102.]:
		fracture(x,-1. if x!=78. else 1.)
	for x in [-128.,-72.,-24.,24.,65.]:
		lamp(x)
	gantry(-65.)
	# Three pairs of cables still run between the maintenance towers.
	var a := tower(-12.)
	var b := tower(60.)
	for i in 2:
		for lift in [0.,2.27,4.52]:
			rig.cable(a[i]+Vector3.UP*lift,b[i]+Vector3.UP*lift,6.+i+lift*.24,.086)
	breakers()


func height(x: float) -> Vector3:
	var z := 110.+.27*x-.00172*x*x
	var h: float = 7.-site.root.global_position.y+.018*x-.00056*x*x
	if x< -132.:
		h -= (-x-132.)*.23
	elif x>78.:
		h -= (x-78.)*.447
	return Vector3(x,h,z)


func axes(x: float) -> Basis:
	return Basis.looking_at(height(x-1.).direction_to(height(x+1.)),Vector3.UP)


func solid(p: Vector3,d: Vector3,b := Basis.IDENTITY) -> void:
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = d
	hit.shape = box
	hit.transform = Transform3D(b,p)
	hull.add_child(hit)


func slab(x: float) -> void:
	var a := height(x)
	var b := height(x+6.)
	var mid := (a+b)*.5
	var turn := axes(x+3.)
	var length := a.distance_to(b)+.23
	var deck := Vector3(14.2,1.48,length)
	art.place("stone",mid-turn.y*.81,deck,GREY,turn)
	solid(mid-turn.y*.74,deck,turn)
	art.place("stone",mid-turn.y*.071,Vector3(13.12,.14,length),TAR,turn)
	for i in [-1.,1.]:
		var curb: Vector3 = mid+turn.x*i*6.74
		if rng.randf()<.86:
			art.place("stone",curb+turn.y*.42,Vector3(.58,.97,length),PALE,turn)
			art.place("steel",curb+turn.y*1.08,Vector3(.13,.16,length),IRON,turn)
			for off in [-1.,1.]:
				art.place("steel",curb+turn.y*.86+turn.z*off*1.55,Vector3(.127,.71,.117),IRON,turn)
		for offset in [2.1,5.1]:
			var girder: Vector3 = mid+turn.x*i*offset-turn.y*2.18
			art.place("steel",girder,Vector3(.29,1.42,length+.07),IRON,turn)
			art.place("steel",girder-turn.y*.65,Vector3(.91,.18,length+.04),RUST,turn)
		if rng.randf()<.76:
			art.place("stone",mid+turn.x*5.96*i,Vector3(.17,.038,length-.15),PALE,turn)
	if int(x)%12==0:
		art.place("stone",mid,Vector3(.19,.051,4.26),OCHRE,turn)
	if x in [-114.,-108.,-102.,-90.,-48.,-42.,-36.,0.,6.,36.,42.,54.,60.,66.]:
		var side := 1. if rng.randf()<.56 else -1.
		var dir := (-turn.z*side).rotated(turn.y,rng.randf_range(-.39,.39))
		car.add(site.root,mid+turn.x*side*3.28,dir,rng.randi_range(1,11),turn.y)


func pier(x: float) -> void:
	var p := height(x)
	var turn := Basis.looking_at(Vector3(1.,0.,.27-.00344*x),Vector3.UP)
	var seat := p-Vector3.UP*3.39
	art.place("stone",seat,Vector3(13.4,1.47,3.06),GREY,turn)
	for side in [-1.,1.]:
		var a: Vector3 = seat+turn.x*side*2.66
		var foot: Vector3 = site.location(a.x,a.z)-Vector3.UP*3.
		var center := (foot+a)*.5
		var size := Vector3(2.02,a.y-foot.y,2.67)
		art.place("stone",center,size,PALE,turn)
		solid(center,size,turn)
		art.place("stone",foot+Vector3.UP*2.2,Vector3(3.1,4.86,3.51),GREY,turn)
		for h in [.21,.83,.91]:
			art.place("stone",foot.lerp(a,h),Vector3(2.32,.37,3.02),GREY,turn)
		var root := a-Vector3.UP*5.1
		rig.bar(root,a+turn.x*2.86*side,1.66,GREY,"stone")


func fracture(x: float,sign_x: float) -> void:
	var pivot := height(x)
	var frame := axes(x)
	for i in 31:
		var tip := pivot+frame.x*rng.randf_range(-6.5,6.5)-frame.y*rng.randf_range(.27,1.41)
		var end := tip-frame.z*sign_x*rng.randf_range(.74,4.28)
		rig.bar(tip,end-Vector3.UP*rng.randf_range(.07,1.46),.106,IRON)
	for j in 15:
		var q := pivot+frame.x*rng.randf_range(-8.,8.)-frame.z*sign_x*rng.randf_range(1.8,6.41)
		var at: Vector3 = site.location(q.x,q.z)
		if not clear(at,3.):
			continue
		var basis := frame*Basis(Vector3.RIGHT,rng.randf_range(.21,1.85))
		var size := Vector3(rng.randf_range(.58,3.85),.79,rng.randf_range(1.63,4.07))
		art.place("stone",at,size,GREY,basis)
		solid(at,size,basis)


func lamp(x: float) -> void:
	var turn := axes(x)
	var base := height(x)+turn.x*6.77
	var tip := base+Vector3.UP*9.6+turn.z*rng.randf_range(-1.24,.63)
	rig.bar(base,tip,.194,IRON,"patinated")
	rig.bar(tip,tip-turn.x*2.96,.164,IRON)
	art.place("steel",tip-turn.x*2.76,Vector3(1.48,.45,.73),GREY,turn)
	art.place("lamp",tip-turn.x*2.76-Vector3.UP*.22,Vector3(1.18,.11,.49),"ffd589",turn)


func tower(x: float) -> Array[Vector3]:
	var anchors: Array[Vector3] = []
	var p := height(x)
	var turn := axes(x)
	for side in [-1.,1.]:
		var base: Vector3 = p+turn.x*side*7.11-Vector3.UP*2.
		var tip := base+Vector3.UP*17.5
		anchors.append(tip)
		for offset in [-.78,.78]:
			var shift: Vector3 = turn.z*offset
			rig.bar(base+shift,tip+shift+Vector3.UP*6.,.39,IRON)
		for i in 12:
			var knot := base+Vector3.UP*i*1.92
			var arm := turn.z*(.78 if i%2 else -.78)
			rig.bar(knot+arm,knot-arm+Vector3.UP*1.92,.158,RUST)
		art.place("beacon",tip+Vector3.UP*6.02,Vector3(.46,.61,.37),"ff6430")
	for y in [14.,17.]:
		rig.bar(p-turn.x*7.22+Vector3.UP*y,p+turn.x*7.22+Vector3.UP*y,.46,RUST)
	return anchors


func gantry(x: float) -> void:
	var b := axes(x)
	var p := height(x)
	for side in [-1.,1.]:
		var foot: Vector3 = p+b.x*side*6.85
		rig.bar(foot,foot+Vector3.UP*9.5,.43,IRON,"patinated")
	for h in [6.7,8.9]:
		rig.bar(p+Vector3.UP*h-b.x*7.,p+Vector3.UP*h+b.x*7.,.37,IRON)
	var front := p+Vector3.UP*7.86
	art.place("steel",front,Vector3(10.84,3.92,.34),"2d5754",b)
	for i in 3:
		art.place("steel",front+b.x*(i*4.81-4.81),Vector3(.17,4.33,.71),GREY,b)
	var text := Label3D.new()
	text.text = "35 E    /    DALLAS"
	text.pixel_size = .011
	text.font_size = 79
	text.transform = Transform3D(b,front+b.z*.29)
	text.modulate = Color("ffebc0")
	text.visibility_range_end = 168.
	site.root.add_child(text)


func clear(p: Vector3,r: float) -> bool:
	var local: Vector3 = p+site.root.global_position-site.world.position
	for road in site.world.roads:
		if road.nearby(local,r):
			return false
	return true


func breakers() -> void:
	# The tram depot below the flyover was stripped for Crucible scrap.
	for i in 34:
		var x := 39.+(i%10)*9.1
		var z := 41.+(i/10)*12.7
		var p: Vector3 = site.location(x,z)
		if not clear(p,5.) or rng.randf()<.38:
			continue
		var q: Vector3 = site.location(x+1.,z+3.2)
		var dir := p.direction_to(q)
		if i%5==0:
			var d := Vector3(5.8,2.36,2.45)
			art.place("steel",p+Vector3.UP*.7,d,IRON)
			solid(p+Vector3.UP*.7,d)
		else:
			car.add(site.root,p,dir.rotated(Vector3.UP,rng.randf_range(-.22,.22)),rng.randi_range(1,11))
