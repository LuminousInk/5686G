extends SceneTree
## Opt-in native check for a pair of independent actors sharing one display mesh.
## A graphical run also checks original vertex positions in live skinned poses.

const Cast = preload("res://tests/mutant_lab/cast.gd")
const Display = preload("res://tests/mutant_lab/detail_display.gd")
const Packet = preload("res://tests/mutant_lab/detail_packet.gd")
const SAMPLES := [0.0, 0.17, 0.49, 0.82, 1.0]
const LIMIT_METRES := 0.0005

var instances := []
var packet := Packet.new()
var maximum := 0.0
var bakes := 0
var first_bake := []
var deformed := false


func _initialize() -> void:
	call_deferred("_run")


func _actor() -> bool:
	var actor := Cast.new()
	var visual := actor.load_actor()
	if not visual:
		return false
	root.add_child(visual)
	visual.position.x = 2.0 * instances.size()
	var player := actor.animator
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.play(player.get_animation_list()[0])
	player.seek(0.0, true)
	var baseline := []
	for item in actor.meshes:
		baseline.append([item.mesh, item.skin, item.transform, item.layers, item.get_active_material(0)])
	instances.append({"actor": actor, "visual": visual, "display": Display.new(),
			"original": baseline, "key": player.current_animation, "clips": player.get_animation_list(),
			"clip": player.get_animation(player.current_animation)})
	return true


func _prepare(args: PackedStringArray) -> bool:
	if args.size() != 2 or not _actor() or not _actor():
		return false
	var a = instances[0]
	var b = instances[1]
	if a.actor.skeleton == b.actor.skeleton or a.actor.animator == b.actor.animator:
		return false
	var wrong := ("0" if args[1].left(1) != "0" else "1") + args[1].substr(1)
	if packet.load_packet(a.actor, args[0], wrong) or a.display.attach(a.actor, packet):
		return false
	if not packet.load_packet(a.actor, args[0], args[1]):
		return false
	var original: String = b.actor.source_digest
	b.actor.source_digest = wrong
	var rejected: bool = not b.display.attach(b.actor, packet)
	b.actor.source_digest = original
	if not rejected or not a.display.attach(a.actor, packet) or not b.display.attach(b.actor, packet):
		return false
	if a.display.attach(a.actor, packet) or Display.new().attach(a.actor, packet):
		return false
	a.display.select(false)
	if Display.new().attach(a.actor, packet):
		return false
	a.display.select(true)
	for i in a.display.meshes.size():
		var first: MeshInstance3D = a.display.meshes[i]
		var second: MeshInstance3D = b.display.meshes[i]
		if first.mesh != second.mesh or first.skin == second.skin or first == second:
			return false
		for wearer in instances:
			var source: MeshInstance3D = wearer.actor.meshes[i]
			var target: MeshInstance3D = wearer.display.meshes[i]
			if source.visible or not target.visible or source.skin != target.skin or \
					target.get_node(target.skeleton) != wearer.actor.skeleton or \
					target.get_active_material(0) != source.get_active_material(0):
				return false
	return true


func _pose(rig: Skeleton3D) -> Array:
	var result := []
	for i in rig.get_bone_count():
		result.append(rig.get_bone_pose(i))
	return result


func _bake(wearer, high: bool) -> Array:
	wearer.display.select(high)
	await process_frame
	await RenderingServer.frame_post_draw
	var result := []
	var parts: Array = wearer.display.meshes if high else wearer.actor.meshes
	for item: MeshInstance3D in parts:
		var mesh := item.bake_mesh_from_current_skeleton_pose()
		if not mesh or mesh.get_surface_count() != 1:
			return []
		var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var basis: Transform3D = wearer.visual.global_transform.affine_inverse() * item.global_transform
		result.append(basis * vertices)
	return result


func _compare(wearer) -> bool:
	var low := await _bake(wearer, false)
	var high := await _bake(wearer, true)
	if low.is_empty() or high.size() != low.size():
		return false
	if first_bake.is_empty():
		first_bake = high
	elif first_bake != high:
		deformed = true
	for i in low.size():
		if low[i].size() > high[i].size():
			return false
		for j in low[i].size():
			var distance: float = low[i][j].distance_to(high[i][j])
			if not is_finite(distance) or distance > LIMIT_METRES:
				return false
			maximum = maxf(maximum, distance)
	bakes += 1
	return true


func _exercise() -> bool:
	var a = instances[0]
	var b = instances[1]
	b.actor.animator.seek(0.33 * b.clip.length, true)
	var held := _pose(b.actor.skeleton)
	var moved := false
	for fraction in SAMPLES:
		a.actor.animator.seek(fraction * a.clip.length, true)
		moved = moved or _pose(a.actor.skeleton) != held
		if DisplayServer.get_name() != "headless" and not await _compare(a):
			return false
		if held != _pose(b.actor.skeleton) or not b.display.meshes[0].visible:
			return false
	if not moved or (bakes > 0 and not deformed):
		return false
	a.display.detach()
	if a.actor.display_instance != 0 or not b.display.active or not b.display.meshes[0].is_visible_in_tree():
		return false
	for wearer in instances:
		wearer.display.detach()
		for i in wearer.actor.meshes.size():
			var item: MeshInstance3D = wearer.actor.meshes[i]
			if not item.visible or wearer.original[i] != [item.mesh, item.skin, item.transform,
					item.layers, item.get_active_material(0)]:
				return false
		var player: AnimationPlayer = wearer.actor.animator
		# Seeking exactly to the final sample stops a non-looping animation.
		if player.get_animation_list() != wearer.clips or player.get_animation(wearer.key) != wearer.clip:
			return false
	return true


func _run() -> void:
	var ok := _prepare(OS.get_cmdline_user_args())
	if ok:
		ok = await _exercise()
	for wearer in instances:
		wearer.display.detach()
		wearer.visual.free()
	await process_frame
	if ok:
		print("PRIVATE detail bakes=", bakes, " max anchor delta mm=", maximum * 1000.0)
		print("PASS detail | pins, shared surfaces, independent poses, visibility, restore")
	else:
		push_error("Detail proof failed. Check the external source and display packet.")
	quit(0 if ok else 1)
