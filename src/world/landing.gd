extends RefCounted

# Abandoned dredge and recovery yard on the Guadalupe. Coordinates are
# relative to the centre of the bridge, with the low bank to the west.
const GREY := "afa18c"
const IRON_TONE := "4d3d31"
const RED := "8d3723"
const RUST := "853e28"
const SEAL := "382c28"
const Stock = preload("res://world/model_stock.gd")
const YELLOW := "c58430"
const MOSS := "466662"
const WOOD := "714d33"
var art := preload("res://world/civic.gd").new()
var rig := preload("res://world/worksites.gd").new()
var rng := RandomNumberGenerator.new()
var root := StaticBody3D.new()
var river: Vector3
var relief
var cache := {}
var surface: float


func build(parent: Node3D,point: Vector3,profile) -> void:
	relief = profile
	river = point
	surface = profile.WATER_Y
	rng.seed = 359013
	parent.add_child(root)
	root.name = "DredgeYard"
	root.position = river
	rig.kit = art
	hut()
	jetty()
	hoist()
	boat()
	var yard := preload("res://world/salvage.gd").new()
	for i in 3:
		var at := grade(-77.+i*6.5,8.+sin(i)*4.8)
		var front := Vector3.FORWARD.rotated(Vector3.UP,.61+i*2.22)
		var along := grade(at.x+front.x,at.z+front.z)
		yard.add(root,at,at.direction_to(along),3+i*4)
	Stock.park(root,38,grade(-84.,12.)-Vector3.UP*.19,-.21)
	Stock.park(root,47,grade(-60.,9.)-Vector3.UP*.04,.57)
	Stock.place(root,64,grade(-67.,3.8),.56,.89,64.)
	for i in 18:
		var p := grade(rng.randf_range(-74.,-61.),rng.randf_range(-3.,3.))
		var color := RED if i%3==1 else MOSS
		art.place("patinated",p+Vector3.UP*.47,Vector3(.66,1.,.66),color)
		for h in [.27,.78]:
			art.place("patinated",p+Vector3.UP*h,Vector3(.68,.053,.68),SEAL)
	art.publish(root,"landing",Vector3(108.,24.,93.))


func grade(x: float,z: float) -> Vector3:
	return Vector3(x,relief.grade(river.x+x,river.z+z,cache)-river.y,z)


func solid(p: Vector3,dims: Vector3,b := Basis.IDENTITY) -> void:
	var body := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = dims
	body.shape = box
	body.transform = Transform3D(b,p)
	root.add_child(body)


func hut() -> void:
	var floor_at := grade(-75.,-9.)
	var bottom := floor_at+Vector3.UP*.27
	var beam := bottom+Vector3.UP*4.6
	var shell := Vector3(14.4,5.7,8.4)
	var mid := bottom+Vector3.UP*1.33
	art.place("brick",mid,shell,"77422f")
	solid(mid,shell)
	for i in 13:
		var q := bottom+Vector3(i*1.16-6.93,2.,4.24)
		art.place("steel",q,Vector3(1.12,4.45,.09),MOSS if i%3 else "735848")
		for j in range(-3,4):
			art.place("steel",q+Vector3(.149*j,0.,.05),Vector3(.039,4.39,.061),RUST)
		if i in [1,2,3,7,8,9,10]:
			art.place("steel",q+Vector3(0.,.71,.07),Vector3(1.04,1.26,.21),"272c2c")
			art.place("steel",q+Vector3(0.,.68,.189),Vector3(.97,.07,.099),GREY)
	var slant := Basis(Vector3.RIGHT,.098)
	for i in 17:
		var p := beam+Vector3(i-8.,.14,1.48)
		var b := slant if i!=14 else Basis(Vector3.RIGHT,-.28)
		art.place("steel",p,Vector3(1.03,.164,13.74),GREY if i%7 else RUST,b)
		for j in 4:
			art.place("steel",p+b*Vector3(.25*j-.36,.081,0.),Vector3(.061,.108,13.73),MOSS,b)
	for x in [-7.,0.,7.]:
		var post := bottom+Vector3(x,0.,7.81)
		rig.bar(post-Vector3.UP*2.,post+Vector3.UP*4.12,.261,WOOD)
		solid(post+Vector3.UP*1.73,Vector3(.25,4.57,.25))
		rig.bar(post+Vector3.UP*2.71,post+Vector3(1.,4.08,0.),.161,WOOD)
		rig.bar(post+Vector3.UP*2.58,post+Vector3(-1.02,4.08,0.),.152,WOOD)
	var signpost := beam+Vector3(0,1.52,2.31)
	for x in [-4.,4.]:
		rig.bar(signpost+Vector3(x,-2.36,0.),signpost+Vector3(x,1.36,0.),.16,SEAL)
	art.place("steel",signpost,Vector3(10.1,2.64,.35),RED)
	var signboard := Label3D.new()
	signboard.text = "RIVER   SALVAGE"
	signboard.pixel_size = .012
	signboard.font_size = 81
	signboard.position = signpost+Vector3.BACK*.21
	signboard.visibility_range_end = 187.
	signboard.modulate = Color("f9d698")
	root.add_child(signboard)
	var mast := beam+Vector3(-5.,9.31,-3.)
	rig.bar(mast-Vector3.UP*10.,mast,.27,SEAL)
	for i in 4:
		var a := mast-Vector3.UP*.96*i
		rig.bar(a-Vector3.RIGHT*1.47,a+Vector3.RIGHT*1.47,.086,IRON_TONE)
	rig.cable(mast,grade(-54.,-14.)+Vector3.UP*9.5,3.86,.074)


func jetty() -> void:
	var anchor := Vector3(-60.,surface+1.1,-16.)
	for j in range(0,26,4):
		for x in [-1.,1.]:
			var tip := anchor+Vector3(2.16*x,rng.randf_range(.68,1.39),-j)
			var foot := grade(tip.x,tip.z)-Vector3.UP*.84
			rig.bar(foot,tip,.36,WOOD,"drum")
			rig.bar(tip-Vector3.UP*.49,tip-Vector3.UP*.24,.39,SEAL,"patinated")
	for x in [-1.9,1.9]:
		var p := anchor+Vector3(x,-.24,0.)
		rig.bar(p,p+Vector3.FORWARD*25.1,.3,SEAL)
	for j in 59:
		if j in [38,40,46,57]:
			continue
		var q := anchor+Vector3(rng.randf_range(-.2,.2),0.,-j*.421)
		var a := Basis(Vector3.UP,rng.randf_range(-.032,.032))
		art.place("steel",q,Vector3(4.77,.23,.37),WOOD if j%7 else GREY,a)
	solid(anchor+Vector3(0,-.091,-12.25),Vector3(4.52,.42,24.86))


func hoist() -> void:
	var p := grade(-54.,-14.)
	var pivot := p+Vector3.UP*3.64
	art.place("stone",p+Vector3.UP*.53,Vector3(6.5,2.68,6.5),GREY)
	art.place("patinated",p+Vector3.UP*2.05,Vector3(4.8,1.3,4.8),SEAL)
	art.place("steel",pivot,Vector3(5.6,2.5,6.53),YELLOW)
	solid(p+Vector3.UP*2.04,Vector3(6.,5.41,6.3))
	var cab := pivot+Vector3(-1.1,2.28,1.)
	art.place("steel",cab,Vector3(2.65,3.,3.66),RUST)
	art.place("steel",cab+Vector3.UP*.37,Vector3(2.78,1.46,3.74),"263536")
	art.place("steel",cab+Vector3.UP*1.6,Vector3(3.4,.22,4.14),GREY)
	var crown := pivot+Vector3(0.,7.6,0.)
	var end := pivot+Vector3(14.,13.,-15.)
	for x in [-.97,.97]:
		var shift: Vector3 = Vector3.RIGHT*x
		var heel: Vector3 = pivot+shift
		rig.bar(heel,crown+shift,.29,SEAL)
		rig.bar(crown+shift,heel+Vector3.BACK*3.2,.21,RED)
		rig.bar(heel,end+shift,.34,YELLOW)
		rig.bar(heel+Vector3.UP*1.73,end+shift+Vector3.UP*1.36,.23,YELLOW)
		rig.bar(crown+shift,end+shift,.078,SEAL)
		for j in 14:
			var a := heel.lerp(end+shift,j/14.)
			var b := heel.lerp(end+shift,(j+1)/14.)
			rig.bar(a+Vector3.UP*1.46*(j%2),b+Vector3.UP*1.46*(1-j%2),.16,RUST)
			rig.bar(a,a-shift,.17,IRON_TONE)
	rig.bar(end-Vector3.RIGHT*1.22,end+Vector3.RIGHT*1.22,.62,RUST)
	var hook := end-Vector3.UP*13.8
	for x in [-.46,.46]:
		rig.bar(end+Vector3.RIGHT*x,hook+Vector3.RIGHT*x,.097,SEAL)
	art.place("steel",hook,Vector3(1.36,1.36,.74),YELLOW)
	rig.bar(hook,hook-Vector3.UP*1.55,.22,SEAL)
	rig.bar(hook-Vector3.UP*1.55,hook+Vector3(.61,-1.3,0.),.24,SEAL)


func boat() -> void:
	var p := Vector3(-55.,surface,-37.)
	for side: float in [-1.,1.]:
		var at: Vector3 = p+Vector3.RIGHT*1.63*side
		rig.bar(at-Vector3.BACK*6.,at+Vector3.BACK*6.,.92,RUST)
		rig.bar(at-Vector3.BACK*6.,p+Vector3(0.,.69,-8.),.82,MOSS)
		rig.bar(at+Vector3.BACK*6.,p+Vector3.BACK*6.,.93,WOOD)
	art.place("steel",p,Vector3(3.3,.43,11.76),GREY)
	var house := p+Vector3(0.,1.24,2.04)
	art.place("steel",house,Vector3(2.47,2.45,3.18),MOSS)
	art.place("steel",house+Vector3.UP*.56,Vector3(2.52,.87,3.25),SEAL)
	art.place("steel",house+Vector3.UP*1.29,Vector3(3.04,.25,3.77),GREY)
	solid(p,Vector3(3.94,.73,12.9))
	solid(house,Vector3(2.47,2.62,3.18))
	var mast := p+Vector3(0,5.,-1.25)
	rig.bar(mast-Vector3.UP*5.,mast,.133,GREY)
	rig.cable(mast,p+Vector3(0.,.62,-7.4),.62,.057)
