extends SceneTree
## Check the exact imported corners and the runtime spin on each equipped row.

const Volley = preload("res://tests/mutant_lab/volley.gd")
const View = preload("res://tests/mutant_lab/lineup_view.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const Rotor = preload("res://tests/mutant_lab/prop_rotor.gd")
const Held = preload("res://tests/mutant_lab/held.gd")
var team := Volley.new()
var world := Node3D.new()
var seen := {}
var checks := 0
var rows := PackedInt32Array()
var shots := 0
var corners := 0
var aligned := true
var sweep := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, context: String) -> bool:
	if ok:
		checks += 1
	else:
		push_error("Rotor check failed " + context)
	return ok


func _bad(source: ArrayMesh, plan: Dictionary) -> bool:
	var n := source.surface_get_array_index_len(0) / 3
	for malformed in [null, 1, {}, [], "first"]:
		if not _check(not Rotor.valid(malformed, n), "wrong type"):
			return false
	for pair in [["first", -1], ["first", 0.5], ["first", n], ["count", 0], ["count", n],
			["count", null], ["indices", "short"], ["pivot", [0, 0]], ["pivot", [0, 0, NAN]], ["extra", 1]]:
		var bad := plan.duplicate(true)
		bad[pair[0]] = pair[1]
		if not _check(not Rotor.valid(bad, n), "bad metadata"):
			return false
	var wrong := plan.duplicate(true)
	wrong.indices = "0".repeat(64)
	if not _check(Rotor.separate(source, wrong).is_empty(), "index order"):
		return false
	# A single triangle in a quad may not steal a shared edge.
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.UP, Vector3.RIGHT, Vector3(1, 1, 0)])
	var indices := PackedInt32Array([0, 1, 2, 1, 3, 2])
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	wrong.first = 0
	wrong.count = 1
	wrong.indices = Rotor.checksum(indices)
	return _check(Rotor.separate(mesh, wrong).is_empty(), "shared vertices")


func _correspondence(source: ArrayMesh, plan: Dictionary, rotor: Rotor) -> bool:
	var a := source.surface_get_arrays(0)
	var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var total := 0
	for part: MeshInstance3D in [rotor.fixed, rotor.moving]:
		var moving := part == rotor.moving
		if part.mesh.surface_get_material(0) != source.surface_get_material(0):
			return false
		var b := part.mesh.surface_get_arrays(0)
		var mapped: PackedInt32Array = b[Mesh.ARRAY_INDEX]
		for k in mapped.size():
			var origin := k
			if moving:
				origin += int(plan.first) * 3
			elif k >= int(plan.first) * 3:
				origin += int(plan.count) * 3
			var i := indices[origin]
			var j := mapped[k]
			for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR]:
				if a[slot] != null and a[slot][i] != b[slot][j]:
					return false
			if a[Mesh.ARRAY_NORMAL][i].distance_to(b[Mesh.ARRAY_NORMAL][j]) > 0.0006:
				return false
			if a[Mesh.ARRAY_TANGENT] != null:
				for t in 4:
					if absf(a[Mesh.ARRAY_TANGENT][i * 4 + t] - b[Mesh.ARRAY_TANGENT][j * 4 + t]) > 0.0006:
						return false
		total += mapped.size()
	corners += total
	return total == indices.size()


func _setup(args: PackedStringArray) -> bool:
	root.add_child(world)
	var line := Node3D.new()
	world.add_child(line)
	line.position = View.MARK
	if args.size() != 2 or not team.open(line, args[0], args[1]):
		return false
	View.new().prepare(world)
	team.game.invincible = true
	team.shot.connect(_shot)
	var data := Take.read(args[0], args[1])
	for i in team.guns.size():
		var ref: Dictionary = data.loadouts[i].ref
		var plan := Take.read(ref.path, ref.sha256)
		var gear := team.guns[i].gear
		if not plan.has("spin"):
			if gear.rotor:
				return false
			continue
		var rotor := gear.rotor
		if not _check(rotor and rotor.intact() and gear.item == rotor.display and rotor.display.visible,
				"visible replacement"):
			return false
		var imported := rotor.original.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var mesh := imported.mesh as ArrayMesh
		if not _check(not imported.is_visible_in_tree() and imported.global_transform.is_equal_approx(
				rotor.moving.global_transform), "preserve source placement"):
			return false
		if rows.is_empty() and not _bad(mesh, plan.spin):
			return false
		if not _check(_correspondence(mesh, plan.spin, rotor), "corner order and shading"):
			return false
		if seen.has(mesh):
			var peer: Rotor = seen[mesh]
			if not _check(peer.fixed.mesh == rotor.fixed.mesh and peer.moving.mesh == rotor.moving.mesh and \
					peer.moving != rotor.moving and peer.fixed != rotor.fixed, "shared art, independent clock"):
				return false
		else:
			seen[mesh] = rotor
		rows.append(i)
	return not rows.is_empty()


func _shot(i: int, start: Vector3, _to: Vector3, _kind: String, hit: bool) -> void:
	shots += 1
	var gear := team.guns[i].gear
	if i != rows[0] or not hit or gear.rotor.drive < 0.999 or start.distance_to(gear.emitter.global_position) > 0.001:
		aligned = false


func _turns() -> bool:
	var i := rows[0]
	var gun := team.guns[i]
	var rotor := gun.gear.rotor
	if not _check(team.order(i), "start one"):
		return false
	var last := 0.0
	for tick in gun.windup + 1 + gun.burst * gun.interval + Volley.Fire.RECOVER:
		if not team.step():
			return false
		var turn := rotor.moving.transform * rotor.neutral.affine_inverse()
		if rotor.about.distance_to(turn * rotor.about) > 0.00001 or not turn.basis.z.is_equal_approx(Vector3.BACK):
			return false
		var advance := angle_difference(last, rotor.angle)
		if advance < -0.00001 or advance > Rotor.RATE + 0.00001:
			return false
		if not rotor.fixed.transform.is_equal_approx(rotor.neutral):
			return false
		for sibling in rows:
			if sibling != i and team.guns[sibling].gear.rotor.angle != 0.0:
				return false
		last = rotor.angle
		sweep += 1
		if tick == 12:
			team.game.modal = "pause"
			for pause in 12:
				if not team.step() or last != rotor.angle:
					return false
			team.game.modal = ""
	if not _check(aligned and shots == gun.burst and rotor.drive == 0.0 and team.can_order(), "fire and settle"):
		return false
	if not _check(team.reset() and rotor.angle == 0.0 and rotor.moving.transform == rotor.neutral, "restart"):
		return false
	if not team.order(i):
		return false
	for tick in 15:
		if not team.step():
			return false
	var before := rotor.angle
	team.guns[i].interrupt(false)
	for tick in 40:
		if not team.step():
			return false
	if not _check(rotor.drive == 0.0 and before > 0.0 and before != rotor.angle and shots == gun.burst,
			"stopped during warning"):
		return false
	if not team.order():
		return false
	team.guns[rows[-1]].gear.rotor.moving.free()
	if not _check(not team.step() and not team.active and not team.stage.visible and shots == gun.burst,
			"missing part stops group"):
		return false
	return _check(not team.reset() and not team.active, "broken mount cannot restart")


func _run() -> void:
	var ok := _setup(OS.get_cmdline_user_args())
	await physics_frame
	await physics_frame
	if ok:
		ok = _turns()
	team.close()
	world.free()
	await process_frame
	if ok:
		print("PASS rotor | checks=%d rows=%d corners=%d ticks=%d shots=%d | pin, motion, pause, stop" % [
			checks, rows.size(), corners, sweep, shots])
	else:
		push_error("Rotor stopped after %d checks and %d ticks" % [checks, sweep])
	quit(0 if ok else 1)
