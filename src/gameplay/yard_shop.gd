class_name YardShop
extends RefCounted

# Shed 9, the one building beside the roundhouse: a brick car shed over the end of its own spur, long enough to keep
# a tank car out of the weather, with two tall steel doors on a rail and the truck nobody ever got round to.
# The doors face +Z before turning, and the rails run in along X = 0.
const WIDE := 11.0
const DEEP := 19.0
const HIGH := 6.0
const GAP := 2.45
const TALL := 5.0
const WAY := [-GAP,0.0,GAP,TALL]
const WRECK := Transform3D(Basis(Vector3(.9,0,.42),Vector3(-.02,1,.03),Vector3(-.42,0,.9)),Vector3(-4.5,-.48,13.4))


static func raise(heap: Node3D, game, row: Array) -> void:
	var paint: Dictionary = game.plots.plan.factions.yard if game.plots else game.data("buildings/plots").factions.yard
	var body := StaticBody3D.new()
	body.name = "Shop"
	body.transform = Transform3D(Basis(Vector3.UP,deg_to_rad(row[2])),Vector3(row[0],0,row[1]))
	heap.add_child(body)
	var kit := BuildWorks.new(paint,"yard_shop",1)
	shell(kit)
	doors(kit)
	clutter(kit)
	mount(body,kit,paint)
	wreck(body)


# Everything a kit has drawn: meshes, solid blocks and lamps.
static func mount(body: Node3D, kit: BuildWorks, paint: Dictionary) -> void:
	var meshes := kit.meshes("yard",paint)
	for spot in meshes:
		var view := MeshInstance3D.new()
		view.mesh = meshes[spot]
		view.layers |= Visuals.BOUNCED
		body.add_child(view)
	for block in kit.solids:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = block[1]
		shape.transform = block[0]
		body.add_child(shape)
	for lamp in kit.lamps:
		var glow := OmniLight3D.new()
		glow.position = lamp[0]
		glow.light_color = lamp[1]
		glow.light_energy = lamp[2]
		glow.omni_range = lamp[3]
		body.add_child(glow)


static func shell(kit: BuildWorks) -> void:
	# Low enough that the rail heads stand clear of it.
	kit.pad(WIDE+.6,DEEP+.6,.09)
	var side := []
	for x: float in [-7.2,-3.6,0.0,3.6,7.2]:
		side.append([x-1.0,2.2,x+1.0,4.2])
	kit.room("brick","brick",WIDE,DEEP,HIGH,[WAY],side,[[-3.4,2.6,-1.4,4.4],[1.4,2.6,3.4,4.4]])
	for turn: float in [90.0,-90.0]:
		kit.push(signf(turn)*WIDE*.5,0,0,turn)
		for hole in side:
			kit.window((hole[0]+hole[2])*.5,hole[1],2.0,2.0,"iron",4,0)
		for x: float in [-9.0,-5.4,-1.8,1.8,5.4,9.0]:
			kit.box("brick",x,0,.17,.5,HIGH-.1,.24)
			kit.box("slab",x,HIGH-.12,.18,.6,.14,.32)
		kit.pop()
	kit.push(0,0,0,90)
	kit.gable("oldzinc",DEEP,WIDE,HIGH,2.4,"brick","tie","rust",.45)
	for x: float in [-6.0,0.0,6.0]:
		kit.vent(x,HIGH+2.35,0,.28,.8)
	kit.pop()
	kit.sign_board(0,HIGH+.25,DEEP*.5+.2,4.6,.9,"SHED 9",false,"dark","bone")
	# Trusses overhead and a plank walk along the car, with the pump it was waiting on.
	for z: float in [-6.4,-2.1,2.1,6.4]:
		kit.beam("tie",Vector3(-WIDE*.5,HIGH-.1,z),Vector3(WIDE*.5,HIGH-.1,z),.2)
		kit.beam("tie",Vector3(0,HIGH-.1,z),Vector3(0,HIGH+2.2,z),.16)
	kit.box("wood",3.5,.95,-2.0,1.5,.09,10.0)
	kit.solid(3.5,.09,-2.0,1.5,.95,10.0)
	for z: float in [-6.8,-3.6,-.4,2.8]:
		for x: float in [2.85,4.15]:
			kit.box("tie",x,.09,z,.14,.88,.14)
	kit.push(3.5,0,3.0,-90)
	for i in 4:
		kit.box("wood",.18+i*.3,.76-i*.22,0,.32,.05,1.3)
	kit.solid(.75,.02,0,1.7,.1,1.3,0,0)
	kit.pop()
	kit.pipe([Vector3(-3.9,.7,-5.0),Vector3(-3.9,3.6,-5.0),Vector3(-1.5,4.5,-3.0)],.07,"rust")
	kit.barrel(-4.3,-5.0,"teal")
	kit.shelves(-5.0,1.5,2.4,90)
	for z: float in [-4.5,4.5]:
		kit.lamp(-2.8,4.7,z,"glow",1.6,9.0)


# Riveted steel leaves hanging from a rail: one run right back, one stuck half way since the war.
static func doors(kit: BuildWorks) -> void:
	var front := DEEP*.5+.34
	kit.box("iron",0,TALL+.22,front+.02,10.6,.16,.18)
	for x: float in [-3.75,3.2]:
		kit.push(x,.1,front)
		kit.box("steel",0,0,0,2.6,TALL+.05,.07)
		for i in 4:
			kit.box("rust",-1.24+i*.827,0,.05,.12,TALL+.05,.04)
		for y: float in [.02,1.65,3.3,TALL-.09]:
			kit.box("rust",0,y,.06,2.6,.12,.05)
		kit.beam("rust",Vector3(-1.2,.12,.075),Vector3(1.2,1.66,.075),.09,.03)
		kit.beam("rust",Vector3(-1.2,1.78,.075),Vector3(1.2,3.3,.075),.09,.03)
		for i in 4:
			for y: float in [.08,1.71,3.36,TALL-.03]:
				kit.ball("iron",Vector3(-1.24+i*.827,y,.095),Vector3(.06,.06,.04),0,3,6)
		for side: float in [-.9,.9]:
			kit.box("iron",side,TALL-.05,.02,.12,.34,.05)
			kit.tube("iron",Vector3(side,TALL+.2,-.02),Vector3(side,TALL+.2,.1),.1,-1,10)
		var grip := 1.05 if x<0 else -1.05
		kit.tube("iron",Vector3(grip,1.2,.14),Vector3(grip,1.7,.14),.025,-1,6)
		kit.solid(0,0,0,2.6,TALL,.12)
		kit.pop()


static func clutter(kit: BuildWorks) -> void:
	kit.barrel(4.6,10.6)
	kit.barrel(5.3,10.4,"teal")
	kit.tyres(4.9,11.7,4)
	kit.pallet(-4.6,5.6,.09,8)
	kit.crate(-4.6,5.6,.8,.24,14)
	kit.lamp(0,TALL+.55,DEEP*.5+.62,"glow",0)


# The settlement's own truck model, stripped and burnt out: no wheels, no gun, down on blocks.
static func wreck(body: Node3D) -> void:
	var stock := load("res://archive/vehicle/truck.gltf") as PackedScene if ResourceLoader.exists("res://archive/vehicle/truck.gltf","PackedScene") else null
	if not stock:
		return
	var model := stock.instantiate()
	for part in model.find_children("*","MeshInstance3D",true,false):
		if part.name!="Body":
			part.hide()
			continue
		for i in part.mesh.get_surface_count():
			var skin: Material = part.mesh.surface_get_material(i).duplicate()
			if skin is BaseMaterial3D:
				skin.albedo_color = Color(.46,.25,.15)
				skin.roughness = 1.0
				skin.metallic = .1
				skin.emission_enabled = false
			part.set_surface_override_material(i,skin)
		part.layers |= Visuals.BOUNCED
	model.transform = WRECK.orthonormalized()
	body.add_child(model)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(2.2,1.7,5.2)
	shape.transform = WRECK.orthonormalized()*Transform3D(Basis(),Vector3(0,1.0,0))
	body.add_child(shape)
