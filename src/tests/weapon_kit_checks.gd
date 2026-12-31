extends SceneTree

# Source-only visual contracts. The separate weapon_equip_route fixture drives the player controls.
const Kit = preload("res://gameplay/weapon_kit.gd")
const Rig = preload("res://actors/humanoid.gd")
const MESHES = {"ember":"Rifle","rattler":"SMG","sundog":"Shotgun","arcwell":"Pistol","zenith":"Rifle"}
var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> bool:
	print("KIT_PASS " if ok else "KIT_FAIL ",label)
	if ok:
		passed += 1
	else:
		failed += 1
	return ok


func run() -> void:
	if change_scene_to_file("res://main.tscn")!=OK:
		quit(2)
		return
	await scene_changed
	var game = current_scene.get_node("Game")
	var arm = game.armory
	var reserve: int = game.bag.count("ammo")
	var stock: Dictionary = arm.snapshot()
	# On a machine with optional art, test the bundled props without replacing any files.
	arm.weapons = arm.weapons.duplicate(true)
	for item in arm.weapons:
		item.mesh_path = ""
	game.convoy.day = 2
	game.convoy.profile = ConvoyState.DEFAULT.duplicate()
	for body in [0,1]:
		game.convoy.profile.body = body
		game.convoy.profile.dye = body+2
		var hands_id := 0
		for i in arm.weapons.size():
			if not check(arm.equip(i) and arm.view is ViewmodelRig,"kit equipped "+arm.weapons[i].id):
				continue
			var view: ViewmodelRig = arm.view
			if not check(view.hands and view.hands.visible and arm.gloves.outfit==Vector2i(body,body+2),"selected body and dye"):
				continue
			if not hands_id:
				hands_id = view.hands.get_instance_id()
			check(hands_id==view.hands.get_instance_id() and view.find_children("*","Skeleton3D",true,false).size()==1,"one pair of hands per outfit")
			check_prop(view,game.weapon.id)
	check(stock==arm.snapshot() and reserve==game.bag.count("ammo"),"switching both outfits leaves clips, upgrades and reserve unchanged")
	check(not Kit.has_mesh(arm.view.get_node("VisualRoot/MuzzlePoint")),"empty nodes cannot qualify as a model")
	mixed_switches(game)
	await guard("male")
	await guard("female")
	current_scene.free()
	for frame in 3:
		await process_frame
	print("WEAPON_KIT_RESULT ",passed,"/",failed)
	quit(1 if failed else 0)


# Wrap the real tracked longarm and its fitted marker in memory only. This
# exercises the static scene contract without loading or shadowing private art.
func mixed_switches(game) -> void:
	var arm = game.armory
	var mount := Node3D.new()
	Kit.mount(mount,Kit.KITS.ember,true)
	for child in mount.get_children():
		child.owner = mount
	var scene := PackedScene.new()
	var packed := scene.pack(mount)
	mount.free()
	if not check(packed==OK,"bundled longarm and marker packed in memory"):
		return
	scene.take_over_path("res://tests/weapon_kit_%d.tscn"%scene.get_instance_id())
	arm.weapons[0].mesh_path = scene.resource_path
	var landings: int = game.player.landed.get_connections().size()
	var pair: Skeleton3D = arm.gloves.hands
	var stock: Dictionary = arm.snapshot()
	for i in 4:
		if not check(arm.equip(0) and arm.view is Viewmodel and arm.view.is_ancestor_of(arm.muzzle),"static prop takes priority"):
			return
		check(arm.view.hands!=null or arm.view.is_ancestor_of(pair),"static prop has its hand pack or the selected gloves")
		if not check(arm.equip(1) and arm.view is ViewmodelRig and arm.view.hands==pair,"return to kit reuses existing gloves"):
			return
		check(game.player.landed.get_connections().size()==landings,"landing listeners remain constant")
	check(stock==arm.snapshot() and game.player.camera.find_children("WeaponView*","Node3D",true,false).size()==1,"mixed switches retain one view and all stock")
	arm.weapons[0].mesh_path = ""


func check_prop(view: ViewmodelRig, id: String) -> void:
	var art := view.get_node("VisualRoot")
	var mesh := art.find_child(MESHES[id],true,false) as MeshInstance3D
	if not check(mesh and mesh.mesh and art.find_children("*","MeshInstance3D",true,false).size()==1,id+" has exactly its bundled prop"):
		return
	var material := mesh.get_active_material(0) as BaseMaterial3D
	check(material and material.albedo_texture and material.use_fov_override and mesh.layers==view.LAYER,id+" textured in the camera layer")
	var model := mesh.get_parent() as Node3D
	var bounds: AABB = model.transform*mesh.get_aabb()
	var tip := view.muzzle.position
	check(art.is_ancestor_of(view.muzzle) and absf(tip.x)<.001 and tip.z<-.2 and bounds.grow(.001).has_point(tip),id+" visible tip inside the prop")
	var support: Vector3 = model.transform*Kit.MARKS[Kit.KITS[id].prop].support
	var sk := view.hands
	var right := sk.get_bone_global_pose(sk.find_bone("middle_01_r")).origin
	var left := sk.get_bone_global_pose(sk.find_bone("middle_01_l")).origin
	check(right.length()<.055 and left.distance_to(support)<.065,id+" hands reach both contact points")
	view.aim = 1
	view.swap_left = 0
	view.pose(Vector3.ZERO,0)
	var top := (view.transform*bounds).end.y
	var chest: Vector3 = view.transform*sk.get_bone_global_pose(sk.find_bone("spine_03")).origin
	check(view.sighted and absf((view.transform*tip).x)<.001 and top<0 and top>-.012 and chest.y<-.2,id+" sightline clear of stock and sleeves")
	view.begin_reload(3)
	view.reload_left = view.reload_duration*.54
	view.pose(Vector3.ZERO,1)
	var moving := sk.get_bone_global_pose(sk.find_bone("middle_01_l")).origin
	var fixed := sk.get_bone_global_pose(sk.find_bone("middle_01_r")).origin
	check(left.distance_to(moving)>.09 and right.distance_to(fixed)<.001 and view.unseated()==3,id+" support hand leaves while the other holds")
	view.reload_left = 0
	view.pose(Vector3.ZERO,1)
	var returned := sk.get_bone_global_pose(sk.find_bone("middle_01_l")).origin
	check(left.distance_to(returned)<.001 and view.unseated()==0,id+" hand returns to the original hold after seating")


func guard(body: String) -> void:
	var actor: Node3D = load("res://first_watch/actors/%s.glb"%body).instantiate()
	root.add_child(actor)
	var sk := actor.get_node("Rig/Skeleton3D") as Skeleton3D
	var glare: Node3D = Rig.barrel_flash()
	actor.add_child(glare)
	check(not PlotGuards.arm(actor,glare) and glare.get_parent()==actor,body+" without an aim animation stays unarmed")
	# Exercise the attachment against the real skeleton independently of its animation library.
	if check(Kit.guard(sk,"hand_r","",glare),body+" accepts the bundled guard attachment"):
		for n in 2:
			await process_frame
		var rifle := sk.find_child("Rifle",true,false) as MeshInstance3D
		check(rifle and rifle.layers!=ViewmodelRig.LAYER and not rifle.get_active_material(0).use_fov_override,body+" world prop retains the world lens")
		var prior := glare.global_position
		var joint := sk.find_bone("hand_r")
		var shift := Vector3(.04,.02,-.1)
		var pose := sk.get_bone_global_pose(joint)
		pose.origin += shift
		sk.set_bone_global_pose(joint,pose)
		for n in 2:
			await process_frame
		check(glare.get_parent().name=="MuzzlePoint" and glare.global_position.distance_to(prior+shift)<.001,body+" flash follows the hand")
	Visuals.pivot(actor,"MuzzlePoint")
	check(not RiggedGun.compatible("rattler",actor),body+" unrelated animation library rejected even with a marker")
	actor.free()
