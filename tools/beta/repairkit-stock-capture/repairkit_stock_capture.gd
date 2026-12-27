extends SceneTree

const ART := "RepairKitSource"
const PATCH := "b63a3402eb0f29ee6de4d556c180c0d975dd29f124fb50d7a28657918ea2b37b"
const WRAPPER := "70b70851acec4972bd563e74f9eeb718a96984b19b12d4aa6b76d43df4a2a7d0"
const OWNER := "83362f4fa230506856f134257d9965100212a708"
var failed := false

func check(ok: bool, text: String) -> void:
	print("PASS " if ok else "HOLD ",text)
	if not ok:
		failed = true

func ticks(count: int) -> void:
	for i in range(count):
		await physics_frame

func nodes(n: Node) -> Array[Node]:
	var out: Array[Node] = [n]
	for c in n.get_children():
		out.append_array(nodes(c))
	return out

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	check(DisplayServer.get_name()!="headless","real graphical window")
	check(RenderingServer.get_current_rendering_method()=="mobile","actual Mobile renderer")
	check(FileAccess.get_sha256("res://gameplay/field_pad.gd")==PATCH and FileAccess.get_sha256("res://archive/prop/repair_kit_source.tscn")==WRAPPER,"exact stock optional model patch and wrapper")
	if failed:
		quit(8)
		return
	var zone := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(zone)
	await ticks(15)
	var game = zone.get_node("Game")
	var body := game.pad.bodies.toolbox as StaticBody3D
	var other := game.pad.bodies.supply_crate as StaticBody3D
	var model := body.get_node_or_null(ART) as Node3D
	check(body.position==Vector3(-4,0,13) and body.get_meta("pickup")=="toolbox" and body.get_child_count()==2 and model!=null and model.is_visible_in_tree(),"actual stock Repair Kit optional source body")
	check(other.position==Vector3(6,0,15) and other.get_meta("pickup")=="supply_crate" and other.get_child_count()==3 and other.get_node_or_null(ART)==null,"original Field Crate unaffected")
	var collider := body.get_child(0) as CollisionShape3D
	check(collider!=null and collider.shape is BoxShape3D and (collider.shape as BoxShape3D).size==Vector3(.68,.46,.44) and collider.position==Vector3(0,.23,0),"actual stock collider exact")
	if failed:
		quit(8)
		return
	var bounds := AABB()
	var first := true
	var meshes := 0
	var tris := 0
	var surfaces := 0
	var slots := 0
	for n in nodes(model):
		check(n is Node3D and not n is CollisionObject3D and not n is CollisionShape3D and not n is Light3D and n.get_script()==null,"trusted imported art role")
		if not n is MeshInstance3D:
			continue
		var m := n as MeshInstance3D
		check(m.mesh!=null,"source mesh present")
		if m.mesh==null:
			continue
		var box := m.global_transform*m.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
		meshes += 1
		tris += m.mesh.get_faces().size()/3
		for i in range(m.mesh.get_surface_count()):
			surfaces += 1
			var mat := m.mesh.surface_get_material(i) as StandardMaterial3D
			check(mat!=null,"native stock source material exists")
			if mat==null:
				continue
			for slot in [BaseMaterial3D.TEXTURE_ALBEDO,BaseMaterial3D.TEXTURE_METALLIC,BaseMaterial3D.TEXTURE_ROUGHNESS,BaseMaterial3D.TEXTURE_NORMAL,BaseMaterial3D.TEXTURE_AMBIENT_OCCLUSION,BaseMaterial3D.TEXTURE_EMISSION]:
				var tex := mat.get_texture(slot)
				if tex!=null:
					slots += 1
					check(tex.get_width()==1024 and tex.get_height()==1024,"actual source texture dimensions")
	check(meshes==6 and tris==14228 and surfaces==6 and slots==24,"actual source counts")
	check((bounds.position-body.global_position).distance_to(Vector3(-.264006534,0,-.192936991))<.00003 and bounds.size.distance_to(Vector3(.528013068,.458179736,.385873983))<.00003,"actual source exact local bounds")
	if failed:
		quit(8)
		return
	# Actual stock game player camera, not a separately authored render scene.
	# No lighting/geometry/HUD/character edits; only player/test camera positioning.
	game.player.position = Vector3(-4,.003,14.35)
	game.player.rotation.y = 0.0
	game.player.move(Vector2.ZERO)
	await ticks(4)
	var camera := game.player.camera as Camera3D
	var target := body.global_position+Vector3(0,.23,0)
	camera.rotation.x = -atan2(camera.global_position.y-target.y,absf(camera.global_position.z-target.z))
	await ticks(4)
	check(game.focus()=="Collect Repair kit","actual stock player can inspect repair kit")
	check(camera==root.get_camera_3d(),"actual active gameplay camera")
	var projection_min := Vector2(INF,INF)
	var projection_max := Vector2(-INF,-INF)
	for x in [bounds.position.x,bounds.end.x]:
		for y in [bounds.position.y,bounds.end.y]:
			for z in [bounds.position.z,bounds.end.z]:
				var p := Vector3(x,y,z)
				check(not camera.is_position_behind(p),"source bounds in front of camera")
				var uv := camera.unproject_position(p)
				projection_min = projection_min.min(uv)
				projection_max = projection_max.max(uv)
	var screen := root.get_visible_rect().size
	check(projection_min.x>=0 and projection_min.y>=0 and projection_max.x<=screen.x and projection_max.y<=screen.y,"source contained within actual frame")
	check((projection_max-projection_min).x>=80 and (projection_max-projection_min).y>=80,"source inspection legible at capture size")
	if failed:
		quit(8)
		return
	# Allow existing stock exposure/HUD to settle. No second capture or render retry.
	for i in range(12):
		await process_frame
	await RenderingServer.frame_post_draw
	check(game.focus()=="Collect Repair kit" and model.is_visible_in_tree(),"final actual scene and focus intact")
	var img := root.get_texture().get_image()
	check(img!=null and img.get_width()==1280 and img.get_height()==720,"actual 1280x720 image")
	var output := OS.get_environment("REPAIRKIT_CAPTURE_DIR")
	check(output.is_absolute_path() and DirAccess.dir_exists_absolute(output),"private receipt directory")
	if failed:
		quit(8)
		return
	check(img.save_png(output+"/Roundhouse-Repair-Kit-Actual-Mobile.png")==OK,"write actual one source screenshot")
	var receipt := {"status":"HOLD" if failed else "PASS","owner_stock_commit":OWNER,"native_engine":Engine.get_version_info(),"renderer":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"scope":"one actual owner stock Roundhouse game camera image; optional CC0 source only; no private R5/phone/mobile performance claim","source_model_id":"LS-8750A8EC32","meshes":meshes,"triangles":tris,"surfaces":surfaces,"texture_slots":slots,"world_bounds":str(bounds),"camera_position":str(camera.global_position),"camera_rotation":str(camera.global_rotation),"projection_min":str(projection_min),"projection_max":str(projection_max),"focus":game.focus(),"image_sha256":FileAccess.get_sha256(output+"/Roundhouse-Repair-Kit-Actual-Mobile.png")}
	var f := FileAccess.open(output+"/receipt.json",FileAccess.WRITE)
	check(f!=null,"write exact capture receipt")
	if f!=null:
		f.store_string(JSON.stringify(receipt,"  "))
		f.close()
	print("REPAIRKIT_OWNER_STOCK_GRAPHICS ",JSON.stringify(receipt))
	quit(8 if failed else 0)
