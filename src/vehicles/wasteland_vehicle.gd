extends VehicleBody3D

const HOME := Vector3(13,.62,15)
const REPAIR := {"metal_scrap":2,"rubber":1}
var game
var bay
var driving := false
var hp := 160
var trunk := InventoryState.new()
var mods: Dictionary
var mounts := {"roof_mount":"","hood_mount":"","bumper_mount":"","chassis_armor":""}
var sockets := {}
var cooldown := {"roof_mount":0,"hood_mount":0}
var drive_axis := Vector2.ZERO
var cameras := []
var hood := false
var impact_wait := 0


func _ready() -> void:
	game = get_parent()
	mods = game.data("vehicles/vehicle_mods").mods
	trunk.catalog = game.bag.catalog
	position = HOME
	mass = 920
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0,-.22,0)
	angular_damp = 2.8
	contact_monitor = true
	max_contacts_reported = 6
	body_entered.connect(impact)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(1.85,.86,3.8)
	shape.position.y = .32
	add_child(shape)
	var root := Visuals.pivot(self,"Chassis")
	var model := Visuals.mount(root,{"mesh_path":"res://archive/vehicle/buggy.gltf"},["Wheel"])
	var hub: MeshInstance3D = model.get_node("Wheel") if model else null
	if hub:
		model.remove_child(hub)
	elif not Visuals.mount(root,game.data("assets/archive_manifest").slots.buggy):
		game.yard.block(root,Vector3(1.8,.6,3.8),Vector3(0,.23,0),Color("8f4527"))
		game.yard.block(root,Vector3(1.63,.7,1.75),Vector3(0,.84,-.26),Color("384244"))
		game.yard.block(root,Vector3(1.76,.12,1.98),Vector3(0,1.21,-.26),Color("ac632d"))
	for x in [-.93,.93]:
		for z in [-1.28,1.28]:
			var wheel := VehicleWheel3D.new()
			wheel.position = Vector3(x,.08,z)
			wheel.wheel_radius = .43
			wheel.wheel_rest_length = .29
			wheel.suspension_travel = .17
			wheel.suspension_stiffness = 38
			wheel.damping_compression = 3.8
			wheel.damping_relaxation = 4.5
			wheel.wheel_roll_influence = .08
			wheel.wheel_friction_slip = 3.1
			wheel.use_as_traction = true
			wheel.use_as_steering = z>0
			add_child(wheel)
			if hub:
				var copy := hub.duplicate()
				copy.rotation.y = PI if x<0 else 0.0
				wheel.add_child(copy)
				continue
			var tire := MeshInstance3D.new()
			var rubber := CylinderMesh.new()
			rubber.top_radius = .43
			rubber.bottom_radius = .43
			rubber.height = .31
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("242325")
			rubber.material = mat
			tire.mesh = rubber
			tire.rotation.z = PI/2
			wheel.add_child(tire)
	if hub:
		hub.free()
	sockets.roof_mount = Visuals.pivot(self,"RoofMount",Vector3(0,1.46,0))
	sockets.hood_mount = Visuals.pivot(self,"HoodMount",Vector3(0,.65,1.4))
	sockets.bumper_mount = Visuals.pivot(self,"BumperMount",Vector3(0,.07,2))
	sockets.chassis_armor = Visuals.pivot(self,"Armor",Vector3(0,.26,0))
	for offset in [Vector3(0,3.1,-6.7),Vector3(0,1.27,.86)]:
		var cam := PhantomCamera3D.new()
		cam.position = offset
		cam.rotation = Vector3(-.26 if offset.z<0 else -.07,PI,0)
		cam.tween_resource.duration = .34
		add_child(cam)
		cameras.append(cam)
	bay = preload("res://vehicles/vehicle_bay.gd").new(self)


func max_hull() -> int:
	return 160+game.progress.bonus("hull")+(80 if mounts.chassis_armor else 0)


func enter_vehicle() -> bool:
	if driving or game.hp<=0 or game.player.position.distance_to(position)>4 or game.modal:
		return false
	driving = true
	sleeping = false
	game.player.set_physics_process(false)
	game.player.collision_layer = 0
	game.player.hide()
	game.yard.select(-1)
	game.conversation.camera.make_current()
	cameras[int(hood)].priority = 30
	return true


func exit_vehicle() -> bool:
	if not driving or linear_velocity.length()>3:
		return false
	for side in [-2.15,2.15]:
		var point := to_global(Vector3(side,1,0))
		var hit: Dictionary = game.ray(point,point-Vector3.UP*3,[get_rid()])
		if hit and hit.normal.y>.9 and (hit.collider.name==&"DepotYard" or String(hit.collider.name).ends_with("Pavement") or hit.collider is Terrain3D):
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = game.player.get_child(0).shape
			query.transform = Transform3D(Basis.IDENTITY,hit.position+Vector3.UP*.94)
			if get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
				leave(hit.position+Vector3.UP*.03)
				return true
	return false


func leave(at: Vector3) -> void:
	driving = false
	drive_axis = Vector2.ZERO
	cameras[int(hood)].priority = 0
	game.player.position = at
	game.player.velocity = Vector3.ZERO
	game.player.collision_layer = 1
	game.player.show()
	game.player.set_physics_process(true)
	game.player.camera.make_current()


func toggle_camera() -> void:
	if driving:
		cameras[int(hood)].priority = 0
		hood = not hood
		cameras[int(hood)].priority = 30


func drive(axis: Vector2) -> void:
	drive_axis = axis.clamp(Vector2(-1,-1),Vector2.ONE)


func _physics_process(delta: float) -> void:
	for slot in cooldown:
		cooldown[slot] = maxi(0,cooldown[slot]-1)
	impact_wait = maxi(0,impact_wait-1)
	var enabled: bool = driving and hp>0 and game.hp>0
	engine_force = drive_axis.y*1700 if enabled and linear_velocity.length()<29 else 0.0
	steering = move_toward(steering,drive_axis.x*.41 if enabled else 0.0,delta*2)
	brake = 32.0 if not enabled or is_zero_approx(drive_axis.y) else 0.0
	if driving:
		game.player.position = position
		if game.hp<=0:
			leave(position+Vector3.UP*2)


func impact(body: Node) -> void:
	if impact_wait>0 or linear_velocity.length()<3:
		return
	var ram: bool = mounts.bumper_mount!=""
	if game.targets.has(body):
		game.hurt(body,70 if ram else 22)
	elif body.name==&"DepotYard":
		return
	hp = maxi(0,hp-(3 if ram else 12))
	impact_wait = 24


func repair() -> bool:
	if hp>=max_hull() or game.player.position.distance_to(position)>4 or not game.bag.exchange(InventoryState.payment(REPAIR)):
		return false
	hp = mini(max_hull(),hp+45)
	return true


func install_vehicle_mod(slot: String, id: String) -> bool:
	if not bay.near() or not mounts.has(slot) or mounts[slot]==id:
		return false
	if id and (not mods.has(id) or mods[id].slot!=slot or not game.bag.exchange(InventoryState.payment(mods[id].cost))):
		return false
	var before := max_hull()
	mounts[slot] = id
	hp = clampi(hp+maxi(0,max_hull()-before),0,max_hull())
	bay.refresh()
	return true


func fire_vehicle_weapon(slot: String) -> bool:
	if not driving or hp<=0 or not cooldown.has(slot) or cooldown[slot]>0 or not mounts[slot]:
		return false
	if not game.bag.exchange({"ammo":-1}):
		return false
	var mod: Dictionary = mods[mounts[slot]]
	cooldown[slot] = int(mod.cooldown)
	var start: Vector3 = sockets[slot].global_position
	var end := start+global_basis.z*90-Vector3.UP*(10 if slot=="roof_mount" else 3)
	var hit: Dictionary = game.ray(start,end,[get_rid(),game.player.get_rid()])
	game.audio.spatial("combat.gunshot",start)
	if hit and game.targets.has(hit.collider):
		game.hurt(hit.collider,int(mod.damage)+game.progress.bonus("vehicle_damage"))
		if mounts[slot]=="rocket_pod":
			for other in game.targets.duplicate():
				if other!=hit.collider and other.position.distance_to(hit.position)<4:
					game.hurt(other,40)
	return true
