extends "res://world/towns/fittings.gd"

const TYPES := ["concrete_dam","spillway","pump_room","brazos_bridge","toll_gate","jersey_barrier"]
const SLATE := "666355"
const CHALK := "c2b293"


func build(kit,kind: String,size: Vector3) -> void:
	start(kit,size)
	match kind:
		"concrete_dam": face()
		"spillway": gate()
		"pump_room": station()
		"brazos_bridge": checkpoint()
		"toll_gate": toll()
		"jersey_barrier": barrier()


func face() -> void:
	var h := s.y
	box(0,h*.5-1.6,0,s.x+.34,h+3.2,7.,SLATE)
	# Cast panels and their crumbling expansion joints, rotated with the wing.
	for j in 4:
		for i in 4:
			if number==0 and j>=2 and i==0:
				continue
			box(4.8-i*3.2,(j+.5)*h*.25,3.59,3.14,h*.25-.047,.26,CHALK if (i+j+number)%4 else "978978")
		box(0,j*h*.25,-3.53,13.1,.12,.14,BLACK)
	box(0,h-.25,0,13.42,.76,8.31,"ad9f84")
	box(0,h+.18,0,13.53,.13,6.6,IRON)
	for x in [-5.97,.0]:
		beam(Vector3(x,-2.4,6.47),Vector3(x,h-.51,4.1),1.26,CHALK,"stone",1.61)
		box(x,h-.29,4.2,1.54,1.,1.72,BONE)
		box(x,1.,5.4,1.51,2.76,3.24,SLATE)
	var crack := Vector3(rng.randf_range(.8,3.2),h-.83,3.776)
	for i in 9:
		var q := crack+Vector3(rng.randf_range(-.59,.77),rng.randf_range(-.96,-.35),0)
		beam(crack,q,.057,BLACK,"stone",.045)
		if i in [2,4]:
			beam(q,q+Vector3(-.83,-.6,0),.03,BLACK,"stone")
		crack = q
	guard(Vector3(-6.4,h+.11,-3.21),Vector3(6.4,h+.11,-3.21),7)
	if number!=1:
		guard(Vector3(-6.4,h+.12,3.3),Vector3(6.4,h+.12,3.3),7)
	else:
		beam(Vector3(-6.4,h+.89,3.3),Vector3(-2.1,h+.07,4.61),.08,RUST)
		for j in 5:
			var a := Vector3(-2.11+j*.23,h-.14,3.67)
			beam(a,a+Vector3(-.2,-1.3+j*.13,.8),.074,RUST)
	if number==0 or number==3:
		var side := -1 if number==0 else 1
		for i in 5:
			box(side*(5.95+i*2.42),-1.,3.2+i*.21,3.74,h+1.6*sin(i*2.61),5.22,"bb9e75","outcrop"+str(i%4))
	else:
		var p := Vector3(3.35,h+.21,0)
		beam(p,p+Vector3.UP*5.21,.16,IRON,"patinated")
		k.place("steel",p+Vector3.UP*5.31,Vector3(1.3,.65,.42),IRON)
		k.place("lamp",p+Vector3(0,5.28,.23),Vector3(1.05,.46,.08),"ffc06a")
	ladder(-3.73,4.38,1.04,h+.11)


func gate() -> void:
	box(0,.27,0,10.,5.45,7.94,SLATE)
	box(0,2.36,3.86,9.94,1.63,.64,BLACK)
	for side: int in [-1,1]:
		var x := side*4.98
		box(x,5.26,0,1.13,15.6,8.55,CHALK)
		box(x,13.51,0,1.62,.95,9.11,SLATE)
		box(x,14.1,.0,1.03,.73,1.87,RUST,"steel")
		box(x,4.75,4.42,.61,10.5,.34,IRON,"steel")
		box(x,4.51,4.62,.21,10.24,.14,BONE)
		var mid := Vector3(2.21*side,2.31,4.64)
		k.place("patinated",mid,Vector3(3.13,4.07,3.13),STEEL,Basis(Vector3.RIGHT,PI*.5))
		k.place("drum",mid+Vector3.BACK*2.13,Vector3(2.86,.25,2.86),BLACK,Basis(Vector3.RIGHT,PI*.5))
		for i in range(-3,4):
			var dx := i*.35
			var length := sqrt(1.39*1.39-dx*dx)
			k.place("steel",mid+Vector3(dx,0,2.29),Vector3(.103,2.*length,.09),RUST)
		beam(mid+Vector3(0,1.91,0),Vector3(side*2.17,12.1,4.43),.089,BLACK)
	gantry(Vector3(-6.01,10.4,4.82),Vector3(6.01,10.4,4.82),2.46,7,.26,RUST)
	box(0,11.54,5.06,11.81,1.71,.26,BLUE,"steel")
	label(Vector3(0,11.53,5.29),1.32,"BELTON DAM")
	box(0,10.23,.06,11.12,.5,7.25,CHALK)
	k.boxes.append([Vector3(0,10.23,.06),Vector3(11.12,.5,7.25)])
	for j in range(-2,3):
		var x := j*1.65
		box(x,9.84,1.14,.57,1.34,3.28,IRON,"steel")
		if j%2==0:
			box(x,11.41,2.95,1.35,1.89,1.35,GOLD,"patinated")
	# One side is seized with the gate up, leaving the spillway accessible.
	for j in 5:
		box(-2.13,6.79+j*.63,3.46,4.51,.57,.41,BLUE,"steel")
	for j in 6:
		box(2.17,5.92+j*.66,3.44,4.47,.61,.4,"87482c","steel",Basis(Vector3.BACK,-.069))
	guard(Vector3(-5.1,10.42,-3.29),Vector3(5.1,10.42,-3.29),6)


func station() -> void:
	box(0,2.,0,12.,8.,24.,RUST,"brick")
	box(0,6.16,0,12.86,.42,24.76,CHALK)
	box(0,6.53,0,12.16,.43,24.11,IRON,"steel")
	for i in 8:
		var z := i*3.-10.51
		box(6.04,3.73,z,.13,3.11,2.39,GLASS)
		box(6.11,3.73,z,.13,3.12,.061,STEEL,"steel")
		for j in 4:
			box(6.14,2.33+j*.91,z,.18,.071,2.63,IRON,"steel")
		box(6.1,2.91,z+1.38,.42,6.14,.34,CHALK)
	shutter(Vector3(1.9,.15,12.22),5.64,4.92,BLUE,.42)
	box(-3.31,1.84,12.16,1.85,3.71,.45,IRON,"steel")
	box(-3.31,2.67,12.46,1.56,1.08,.16,GLASS)
	box(0,6.97,12.16,10.,1.55,.54,BLUE,"steel")
	label(Vector3(0,6.96,12.57),.92,"PUMP HOUSE")
	for i in 3:
		cooler(Vector3(-1.,6.69,-6.+4.17*i),1.29)
		var z := i*2.8-7.
		beam(Vector3(5.4,1.48,z),Vector3(10.,1.48,z),1.37,BLUE,"patinated")
		beam(Vector3(10,1.48,z),Vector3(10.,-1.5,z),1.37,BLUE,"patinated")
		box(10.,1.48,z,1.4,1.4,1.4,BLUE,"round")
		for x in [6.65,8.29,9.3]:
			box(x,1.48,z,1.62,.17,1.62,RUST,"patinated",Basis(Vector3.BACK,PI*.5))


static func settling_pool(root: Node3D) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/cities/acequia.gdshader")
	mat.set_shader_parameter("ripples",preload("res://world/materials/rock023_nrm_rgh.webp"))
	var ribbon := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(25.8,39.6)
	ribbon.mesh = plane
	ribbon.name = "Tailwater"
	ribbon.material_override = mat
	ribbon.position = Vector3(0,-19.69-root.global_position.y,12.5)
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ribbon)


# Scenery stays with the loot body, so a pickup never leaves part of
# itself behind. Only these three explicit instances use this finish.
const BANK := ["belton_drum_06","belton_water_07","belton_metal_scrap_08"]


func salvage(kit,key: String,size: Vector3) -> void:
	start(kit,size)
	match key:
		"belton_drum_06":
			box(0,.46,0,.62,.94,.62,RUST,"patinated")
			for y in [.04,.32,.68,.89]:
				box(0,y,0,.661,.061,.661,IRON,"patinated")
			box(.15,.94,.08,.09,.086,.09,BONE,"drum")
			box(0,.47,0,.636,.18,.636,GOLD,"drum")
		"belton_water_07":
			box(0,.14,0,.18,.28,.18,"37696c","drum")
			box(0,.28,0,.17,.11,.174,BLUE,"round")
			box(0,.16,0,.185,.094,.185,BONE,"drum")
			box(0,.34,0,.078,.072,.078,GOLD,"drum")
		"belton_metal_scrap_08":
			for j in 4:
				box(.035*j,.039+.054*j,0,.24,.07,.46,IRON if j%2 else RUST,"steel",Basis(Vector3.UP,j*1.31))


func checkpoint() -> void:
	# The two starting abutments sit outside the carriageway.
	box(0,1.52,0,3.94,5.1,5.9,"786d59")
	for side: int in [-1,1]:
		box(side*1.99,2.91,0,.08,1.31,5.31,GLASS)
		for j in 7:
			box(side*2.05,2.91,-2.59+.86*j,.074,1.39,.097,SAND,"steel")
		box(0,2.9,side*2.99,3.56,1.36,.083,GLASS)
		for j in 5:
			box(-1.62+j*.81,2.91,side*3.067,.087,1.5,.12,BONE)
		box(0,1.74,side*3.01,3.9,.32,.21,RED,"steel")
		for z in [-2.76,2.76]:
			box(side*1.84,1.27,z,.32,5.34,.36,BONE)
	box(0,4.14,0,4.85,.36,6.66,STEEL,"steel")
	guard(Vector3(-2.,4.36,-2.72),Vector3(-2.,4.36,2.72),4)
	guard(Vector3(2.,4.36,-2.72),Vector3(2.,4.36,2.72),4)
	box(0,4.09,3.33,4.76,.76,.15,IRON)
	label(Vector3(0,4.12,3.44),.51,"RECON   01" if number==0 else "RECON   02")
	for j in 4:
		box(.62,.52+j*.24,3.12,2.24,.16,.18,SAND,"steel")
	beam(Vector3(-1.23,4.22,-1.61),Vector3(-1.23,9.01,-1.61),.12,STEEL)
	for j in 5:
		box(-1.23,7.61+j*.32,-1.61,1.45-j*.21,.051,.067,IRON,"steel")
	box(-1.23,9.12,-1.61,.21,.32,.21,RED,"beacon")
	for x in [-1.34,.0,1.34]:
		box(x,4.73,2.62,1.11,.52,.53,IRON,"steel")
		box(x,4.73,2.93,.88,.39,.11,LAMP,"lamp")


func toll() -> void:
	gantry(Vector3(-8.67,.02,0),Vector3(8.67,.02,0),1.3,12,.146,STEEL)
	for side: int in [-1,1]:
		var q := Vector3(7.71*side,0,0)
		beam(q+Vector3.DOWN*7.,q+Vector3.UP*1.53,.35,IRON)
		for i in 5:
			k.place("steel",q+Vector3.DOWN*(1.33+i*.57),Vector3(.42,.22,.42),GOLD)
	box(0,.72,.21,9.17,1.67,.36,"693928","steel")
	label(Vector3(0,.72,.48),1.25,"WACO")
	for i in [-1,1]:
		box(i*5.63,.72,.21,1.21,1.21,.35,BLACK)
		box(i*5.63,.72,.43,.56,.56,.19,LAMP,"beacon")


func barrier() -> void:
	# Each barrier sits sideways to traffic, with reflectors on both ends.
	box(0,.22,0,2.99,.96,.64,SLATE)
	box(0,1.32,0,2.94,1.52,.37,"89795f")
	box(0,2.04,0,3.03,.14,.47,IRON,"steel")
	for side: int in [-1,1]:
		box(0,.69,.22*side,2.99,.54,.15,SAND,"stone",Basis(Vector3.RIGHT,-side*.34))
		box(0,1.51,side*.2,2.82,.82,.064,BLACK)
		for i in 5:
			box(-1.01+.51*i,1.53,side*.26,.24,.8,.061,GOLD,"steel",Basis(Vector3.BACK,-.48*side))
		box(1.48*side,1.31,0,.049,1.52,.37,RUST,"steel")
		for j in 3:
			box(1.51*side,1.1+.29*j,0,.055,.15,.34,GOLD if j!=1 else BONE,"steel")
		if number%3:
			box(.98*side,2.13,0,.16,.16,.36,LAMP,"lamp")
		box(side*.84,.28,.32*side,.56,.16,.051,BLACK)
