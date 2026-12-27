extends RefCounted

var game
var floor_root: Node3D
var sequence := 0


func prop(key: String,at: Vector3,size: Vector3,yaw := 0.) -> void:
	var spec: Dictionary = game.corridor.resolver.spec("prop."+key,size,Color("665541"),key.capitalize())
	spec.instance_id = str(floor_root.get_parent().get_parent().name)+"_"+key+str(sequence)
	sequence += 1
	var body: Node3D = game.corridor.resolver.create(spec)
	body.position = at
	body.rotation.y = yaw
	floor_root.add_child(body)


func install(session,room: Node3D,key: String) -> void:
	if key=="reactor_control":
		return
	game = session
	floor_root = Node3D.new()
	floor_root.name = "Furnishings"
	floor_root.position = room.get_node("FloorCenter").position
	room.add_child(floor_root)
	var brass := Color("ffa658")
	match key:
		"blast_bunker":
			for i in 4:
				prop("vault_bunk",Vector3(-7+i*3,0,-4),Vector3(1.6,1.3,2.3))
			prop("counter",Vector3(6,0,-3),Vector3(2.2,1.,1.))
			prop("radio",Vector3(6,.95,-3),Vector3(.72,.46,.55))
			prop("military_crate",Vector3(7,0,2),Vector3(1.4,1.,1.))
			prop("chair",Vector3(6,0,-1.6),Vector3(.7,1.,.7),PI)
			game.hub.sign_at(floor_root,"FORT HOOD    /    RECON",Vector3(0,3,-5.8))
		"mart_shell":
			if preload("res://world/model_stock.gd").ready():
				preload("res://world/field_collections.gd").new().in_store(floor_root)
			for x in [-18.,-11.,11.,18.]:
				prop("counter",Vector3(x,0,12),Vector3(3.1,1.2,1.2))
				prop("shopping_cart",Vector3(x+2,0,12),Vector3(1.,1.4,1.35))
				prop("shelf",Vector3(x,0,-13.6),Vector3(2.4,2.5,1.))
			game.hub.sign_at(floor_root,"CHECKOUT     1  –  4",Vector3(0,4.3,12))
		"vault25_door":
			brass = Color("50ffe2")
			for side in [-1,1]:
				for i in 4:
					var at := Vector3(side*6,0,-7+i*4)
					prop("shelf",at,Vector3(2.3,2.4,1.2),PI*.5)
					for j in 3:
						game.hub.part(floor_root,at+Vector3(0,1.78,.48*j-.48),Vector3(.59,.82,.58),"903245",true)
			game.hub.sign_at(floor_root,"25    /    SEED BANK",Vector3(0,3,-9.8))
		"corporate_vault":
			brass = Color("83ff88")
			for i in 5:
				var rack := Vector3(-6+2.9*i,0,-6.)
				game.hub.part(floor_root,rack+Vector3.UP*1.86,Vector3(2.,3.72,1.4),"29312d")
				for j in 11:
					game.hub.part(floor_root,rack+Vector3(0,.37+j*.29,.72),Vector3(1.8,.14,.1),"668a63")
			prop("counter",Vector3(-1,0,1),Vector3(2.2,1.,1.))
			prop("chair",Vector3(-1,0,2.3),Vector3(.78,1.1,.8),PI)
			game.hub.sign_at(floor_root,"CALIX   /   EXECUTIVE ACCESS",Vector3(0,4.4,-5))
	for side in [-1,1]:
		var light := OmniLight3D.new()
		light.position = Vector3(side*4,2.7,-2)
		light.light_color = brass
		light.light_energy = 1.6
		light.omni_range = 6.
		floor_root.add_child(light)
