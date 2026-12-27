extends RefCounted

# The abandoned campus tram stop sits west of the southbound rail line.
# Leave the line, Capitol entrance, bounty board and caravan exit clear.
const IRON := "53473c"
const PALE := "c2ac8d"
const BRICK := "9f5941"
const GREEN := "477873"
const Salvage = preload("res://world/salvage.gd")
const Plants = preload("res://world/dry_scrub.gd")
const Batch = preload("res://world/static_batch.gd")
var yard
var art
var rubble := RandomNumberGenerator.new()
var hull := StaticBody3D.new()


func ground(x: float,z: float) -> Vector3:
	return yard.location(x-63.,z-3376.)


func solid(p: Vector3,dimensions: Vector3) -> void:
	var body := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = dimensions
	body.position = p
	body.shape = box
	hull.add_child(body)


func lamp(x: float,z: float,angle: float) -> void:
	var p := ground(x,z)
	var b := Basis(Vector3.FORWARD,angle)
	art.place("drum",p+Vector3.UP*.32,Vector3(.46,.81,.46),IRON)
	art.place("bough",p+b*Vector3.UP*2.86,Vector3(.19,5.91,.19),IRON,b)
	art.place("steel",p+b*Vector3.UP*5.65,Vector3(2.43,.089,.103),IRON,b)
	for k in [-1.,1.]:
		var arm := p+b*Vector3(1.14*k,5.65,0)
		art.place("steel",arm-b*Vector3(.56*k,.37,0),Vector3(.076,1.28,.091),IRON,b*Basis(Vector3.BACK,-k*.99))
		if rubble.randf()<.13:
			continue
		art.place("calotte",arm,Vector3(.75,.42,.75),IRON,b)
		art.place("round",arm-b*Vector3.UP*.13,Vector3(.43,.44,.43),PALE,b)
	solid(p+Vector3.UP*.99,Vector3(.32,2.08,.32))


func shelter() -> void:
	var p := ground(-58.,3358.)
	for x in [-5.,0.,5.]:
		var pole := p+Vector3(x,1.69,0)
		art.place("steel",pole,Vector3(.19,3.63,.23),GREEN)
		solid(pole,Vector3(.21,3.63,.24))
		for side in [-1,1]:
			art.place("steel",pole+Vector3(0,1.4,.67*side),Vector3(.14,.148,1.96),IRON,Basis(Vector3.RIGHT,-.51*side))
	for i in 15:
		if i in [2,3,11]:
			continue
		var top := p+Vector3(i*.805-5.64,3.5,0)
		var b := Basis(Vector3.RIGHT,.6 if i==1 else .11)
		art.place("steel",top,Vector3(.83,.071,4.3),GREEN if i%3 else BRICK,b)
		for x in range(-2,3):
			art.place("steel",top+Vector3(x*.164,.045,0),Vector3(.036,.081,4.3),IRON,b)
	for i in 2:
		var bench := p+Vector3(-2.54+i*4.95,.52,.66)
		art.place("steel",bench,Vector3(4.11,.14,.54),BRICK)
		for x in [-1.64,1.64]:
			art.place("stone",bench+Vector3(x,-.39,0),Vector3(.2,.71,.45),IRON)
		solid(bench+Vector3.DOWN*.25,Vector3(4.11,.65,.54))
	var sign_at := p+Vector3(0,3.34,2.13)
	art.place("steel",sign_at,Vector3(8.65,.86,.16),GREEN)
	art.labels.append([sign_at+Vector3.BACK*.1,.006,56,Color("f9d592"),"UNIVERSITY    •    SOUTH MALL"])


func arcade() -> void:
	# A broken covered walk, exposing the brick cores of the piers.
	for j in 11:
		var p := ground(-72.,3318.+j*4.)
		var h: float = 5.45 if j<4 or j>7 else [2.8,.75,1.35,4.7][j-4]
		var center := p+Vector3.UP*(h*.5-.42)
		art.place("brick",center,Vector3(1.13,h+.84,1.13),BRICK)
		art.place("stone",p+Vector3.UP*.15,Vector3(1.57,.87,1.57),PALE)
		solid(center,Vector3(1.13,h+.84,1.13))
		if h>=5.:
			art.place("stone",p+Vector3.UP*h,Vector3(1.55,.51,1.55),PALE)
			if j in [0,1,2,8,9]:
				var v := ground(-72.,3322.+j*4.)-p
				var b := Basis(Vector3.RIGHT,-atan2(v.y,v.z))
				art.place("stone",p+v*.5+Vector3.UP*(h+.49),Vector3(1.34,.66,v.length()+.21),PALE,b)
				art.place("steel",p+v*.5+Vector3.UP*(h+.88),Vector3(1.53,.19,v.length()+.25),GREEN,b)
		else:
			for i in 6:
				var m := p+Vector3(rubble.randf_range(-.46,.46),h+.16,rubble.randf_range(-.39,.39))
				art.place("steel",m,Vector3(.034,rubble.randf_range(.41,1.42),.034),IRON,Basis(Vector3.BACK,rubble.randfn(.08,.41)))


func build(site) -> void:
	yard = site
	art = site.kit
	rubble.seed = 3316
	hull.name = "Mall"
	site.root.add_child(hull)
	arcade()
	shelter()
	for x in [-84.,-61.,-38.,-16.,33.,45.]:
		lamp(x,3339.,rubble.randfn(.04,.13))
	for x in [-37.,-61.]:
		for z in [3315.,3328.,3354.,3372.]:
			lamp(x,z,rubble.randfn(.03,.071))
	# Severed paving around the tower, worn away along the rail embankment.
	for i in range(-14,15):
		var z := 3341.+i*2.4
		for x in [-57.6,-38.4]:
			if rubble.randf()<.18:
				continue
			var p := ground(x,z)
			var direction := ground(x,z+1.)-ground(x,z-1.)
			var pitch := -atan2(direction.y,direction.z)
			art.place("stone",p-Vector3.UP*.16,Vector3(2.54,.44,2.39),PALE,Basis(Vector3.RIGHT,pitch))
	var remains := Batch.new()
	remains.template = Plants.new().mesh(2)
	for i in 29:
		var x := rubble.randf_range(-107.,-63.)
		var z := rubble.randf_range(3270.,3378.)
		if absf(x+72.)<3.:
			continue
		var p := ground(x,z)
		var b := Basis(Vector3.UP,rubble.randf()*TAU).scaled(Vector3.ONE*rubble.randf_range(3.5,8.9))
		remains.add(Transform3D(b,p))
	remains.publish(site.root,"OldOaks",Plants.material(),385.)
	for i in 296:
		var angle := rubble.randf()*TAU
		var p := ground(rubble.randfn(-72.,4.3),rubble.randfn(3341.,12.8))
		var scale := rubble.randf_range(.21,1.08)
		var b := Basis(Vector3.UP,angle)*Basis(Vector3.FORWARD,rubble.randfn(.0,.69))
		art.place("brick",p,Vector3(.66,.42,.29)*scale,BRICK if i%3 else PALE,b)
	var lot := Salvage.new()
	for row in [[-49.,3368.,.3,2],[-43.,3375.,.09,4],[-75.,3365.,-1.7,0],[-81.,3370.,-1.5,5],
			[-11.,3329.,-.45,3],[37.,3333.,-1.92,1],[47.,3314.,-.2,2]]:
		var p := ground(row[0],row[1])
		var v := Vector3.FORWARD.rotated(Vector3.UP,row[2])
		var end := ground(row[0]+v.x*1.5,row[1]+v.z*1.5)
		var start := ground(row[0]-v.x*1.5,row[1]-v.z*1.5)
		lot.add(site.root,p,start.direction_to(end),row[3])
