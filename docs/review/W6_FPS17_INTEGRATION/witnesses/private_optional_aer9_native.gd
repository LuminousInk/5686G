extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func ticks(n: int) -> void:
	for i in n:
		await physics_frame
func run() -> void:
	var zone := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(zone)
	await ticks(20)
	var game = zone.get_node("Game")
	var view = game.armory.view
	var has: bool = game.weapon.id=="ember" and view.hands!=null and view.cell!=null and view.muzzle!=null
	if not has:
		print("ACTUAL_AER9_HOLD missing model components")
		quit(2)
		return
	var meshes: Array[Node] = view.cell.get_parent().find_children("*","MeshInstance3D",true,false)
	var triangles := 0
	var texture_dims := {}
	var real_mesh_count := 0
	for n in meshes:
		var mesh_node := n as MeshInstance3D
		# Only the actual source rifle mesh children, not hand meshes or transient VFX.
		if not (String(mesh_node.name).begins_with("Part") or mesh_node.name==&"Cell"):
			continue
		real_mesh_count += 1
		for i in mesh_node.mesh.get_surface_count():
			var a: Array = mesh_node.mesh.surface_get_arrays(i)
			var ix: Variant = a[Mesh.ARRAY_INDEX]
			triangles += int((ix.size() if ix!=null and ix.size()>0 else a[Mesh.ARRAY_VERTEX].size())/3)
			var material: Material=mesh_node.get_active_material(i)
			if material is BaseMaterial3D:
				for info in material.get_property_list():
					if info.type==TYPE_OBJECT:
						var tex: Variant=material.get(info.name)
						if tex is Texture2D:
							texture_dims[str(tex.get_instance_id())]=[tex.get_width(),tex.get_height()]
	var textures_ok := not texture_dims.is_empty()
	for dim in texture_dims.values():
		textures_ok=textures_ok and dim[0]>0 and dim[1]>0 and dim[0]<=2048 and dim[1]<=2048
	var bones: int = view.hands.rig.get_bone_count()
	var hand_bones: bool = view.hands.rig.find_bone("hand_r")>=0 and view.hands.rig.find_bone("hand_l")>=0 and view.hands.rig.find_bone("lowerarm_r")>=0 and view.hands.rig.find_bone("lowerarm_l")>=0
	var before_rounds: int = game.rounds
	var before_ap: int = game.ap
	game.shoot()
	var shot_ok: bool = game.rounds==before_rounds-1 and game.ap<before_ap
	var before_reserve: int = game.bag.count(game.weapon.ammo_id)
	var home: Vector3 = view.cell_home
	var reloaded: bool = game.reload_weapon()
	var max_cell_travel := 0.0
	for i in 100:
		await physics_frame
		max_cell_travel=maxf(max_cell_travel,view.cell.position.distance_to(home))
	var reload_ok: bool = reloaded and game.rounds==before_rounds and game.bag.count(game.weapon.ammo_id)==before_reserve-1 and view.reload_left<=0 and max_cell_travel>.001 and view.cell.position.distance_to(home)<.001
	var ok: bool = real_mesh_count==6 and triangles==33027 and textures_ok and bones>0 and hand_bones and shot_ok and reload_ok and view.muzzle.global_position.is_finite()
	print("ACTUAL_AER9_NATIVE ",JSON.stringify({"mounted":has,"native_rifle_mesh_count":real_mesh_count,"native_rifle_triangles":triangles,"native_texture_dimensions":texture_dims.values(),"native_textures_ok":textures_ok,"hands_bones":bones,"hand_bones":hand_bones,"muzzle_finite":view.muzzle.global_position.is_finite(),"accepted_virtual_shot":shot_ok,"actual_reload_and_cell_motion":reload_ok,"cell_max_local_travel":max_cell_travel,"ok":ok}))
	quit(0 if ok else 2)
