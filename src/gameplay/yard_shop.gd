class_name YardShop
extends RefCounted

# Shed 9, the one building beside the roundhouse: a brick car shed over the end of its own spur, long enough to keep
# a tank car out of the weather, with two tall steel doors on a rail and the truck nobody ever got round to.
# The doors face +Z before turning, which is square at the turntable, and the rails run in along X = 0.
const Yard := preload("res://gameplay/buildings/yard.gd")
const WIDE := 11.0
const DEEP := 19.0
const FLOOR := .09
const HIGH := 6.0
const GAP := 2.45
const TALL := 5.0
const WAY := [-GAP,0.0,GAP,TALL]
const WRECK := Transform3D(Basis(Vector3(.9,0,.42),Vector3(-.02,1,.03),Vector3(-.42,0,.9)),Vector3(-7.2,-.72,9.6))


static func raise(heap: Node3D, game, row: Array) -> void:
	var paint: Dictionary = game.plots.plan.factions.yard if game.plots else game.data("buildings/plots").factions.yard
	var body := StaticBody3D.new()
	body.name = "Shop"
	body.transform = Transform3D(Basis(Vector3.UP,deg_to_rad(row[2])),Vector3(row[0],0,row[1]))
	heap.add_child(body)
	var kit := BuildWorks.new(paint,"yard_shop",1)
	shell(kit)
	rail(kit)
	clutter(kit)
	mount(body,kit,paint)
	ShedDoor.hang(body,game,paint)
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
	kit.pad(WIDE+.6,DEEP+.6,FLOOR)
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


# The rail the two leaves run on. The leaves themselves are in shed_door.gd.
static func rail(kit: BuildWorks) -> void:
	kit.box("iron",0,TALL+.22,DEEP*.5+.36,10.6,.16,.18)


static func clutter(kit: BuildWorks) -> void:
	kit.barrel(4.6,10.6)
	kit.barrel(5.3,10.4,"teal")
	kit.tyres(4.9,11.7,4)
	kit.pallet(-4.6,5.6,FLOOR,8)
	# The pallet has 90 mm runners and 25 mm boards.
	kit.crate(-4.6,5.6,.8,FLOOR+.09+.025,14)
	kit.lamp(0,TALL+.55,DEEP*.5+.62,"glow",0)
	# The repair crew left a wheelset and their welding bottles between
	# the shelves and the pallet, clear of the walk to the tanker valve.
	# The faceted rims start 5 mm above the wheelset's local origin.
	kit.push(0,FLOOR-.005,0)
	Yard.wheels(kit,-4.22,3.82,-9)
	kit.pop()
	kit.push(-5.18,FLOOR,4.65)
	kit.bottle(0,-.15,"teal")
	kit.bottle(0,.15,"red")
	kit.solid(0,0,0,.24,1.36,.54)
	kit.pop()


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
				skin.albedo_color = Color(.74,.44,.29)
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
