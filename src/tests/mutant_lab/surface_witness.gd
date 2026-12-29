extends SceneTree
## Checks real player rays, garment tags, posed equipment and both sides of
## the capsule boundary. Requires the opt-in private plates input.

const Line = preload("res://tests/mutant_lab/reactive_line.gd")
const Surface = preload("res://tests/mutant_lab/equipped_surface.gd")
const View = preload("res://tests/mutant_lab/lineup_view.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")

var team := Line.new()
var world := Node3D.new()
var start: Vector3
var checks := 0
var rays := 0
var impacts := 0
var metal := 0
var last := -1
var touched := &""
var place: Vector3
var cover := {}


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> bool:
	if not ok:
		push_error("Equipped surface failure at " + note)
		return false
	checks += 1
	return true


func _contact(index: int, at: Vector3, normal: Vector3, category: StringName, hot: bool) -> void:
	impacts += 1
	metal += int(hot)
	last = index
	touched = category
	place = at + normal * 0.03


func _setup() -> bool:
	root.add_child(world)
	world.position = View.MARK
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or not team.open(world, args[0], args[1]) or not team.surface.ready:
		return false
	team.contacted.connect(_contact)
	start = team.player.camera.global_position
	var data := Take.read(args[0], args[1])
	var tags := Take.read(data.plates.path, data.plates.sha256)
	var gear := team.arsenal.items[0]
	var armor := team.surface.clothes[0]
	var first: Dictionary = tags.wardrobes[0]
	var bits: PackedByteArray = first.metal.hex_decode()
	var j := armor.corners[0]
	bits[j >> 3] ^= 1 << (j & 7)
	for field in ["kit", "shape", "metal"]:
		var bad := first.duplicate()
		bad[field] = bits.hex_encode() if field == "metal" else "0".repeat(64)
		if not _check(Surface.mask_for(gear, armor, bad).is_empty(), "wrong " + field):
			return false
	var other: Variant = tags.wardrobes[1]
	if not _check(Surface.mask_for(gear, armor, other).is_empty(), "swapped outfit"):
		return false
	var row := first.duplicate()
	for value in [null, "", 0, first.metal + "00", "+" + first.metal.substr(1)]:
		row.metal = value
		if not _check(Surface.mask_for(gear, armor, row).is_empty(), "malformed tags"):
			return false
	tags.wardrobes.pop_back()
	return _check(not Surface.new().open(team.arsenal.items, tags), "missing outfit")


func _scan(i: int) -> Dictionary:
	var wearer := team.arsenal.items[i].wearer
	var frame := wearer.visual.global_basis.orthonormalized()
	var shooter := team.shooters[i]
	var shape := shooter.get_child(0) as CollisionShape3D
	var capsule := shape.shape as CapsuleShape3D
	var found := {}
	for y in range(1, 13):
		for x in range(-3, 4):
			var offset := Vector3(x * capsule.radius / 5.0, y * capsule.height / 13.0, 0.0)
			var end := start.lerp(shooter.global_position + frame * offset, 1.3)
			var gate := team.game.ray(start, end, [team.player.get_rid()])
			if gate.get("collider") != shooter:
				continue
			rays += 1
			var actual := team.surface.contact(i, start, end)
			var kind := "gap"
			if actual:
				kind = "plate" if actual.metal else String(actual.surface)
				if actual.normal.dot(end - start) > 0.0001 or not actual.normal.is_normalized():
					return {}
				if cover.is_empty() and start.distance_to(actual.position) > start.distance_to(gate.position) + 0.15:
					cover = {"at": gate.position.lerp(actual.position, 0.5), "end": end, "shooter": shooter}
			if not found.has(kind):
				found[kind] = {"end": end, "hit": actual}
	return found


func _test(i: int) -> bool:
	var trial := _scan(i)
	if not _check(trial.has_all(["gap", "armor", "body", "plate", "equipment"]), "visible layers %d" % i):
		return false
	var before := impacts
	if not _check(not team.point(start, trial.gap.end, false) and impacts == before, "between surfaces"):
		return false
	for key in ["body", "armor", "equipment", "plate"]:
		var sample: Dictionary = trial[key]
		var expected: Dictionary = sample.hit
		var slot: int = team.pool.next.burst
		var count := metal
		if not _check(team.point(start, sample.end, false), "selected " + key):
			return false
		before += 1
		if not _check(impacts == before and last == i and touched == expected.surface, "response " + key):
			return false
		if not _check(place.distance_to(expected.position + expected.normal * 0.03) < 0.0001, "contact point"):
			return false
		var puff: CPUParticles3D = team.pool.bursts[slot][0]
		if key == "plate":
			if not _check(metal == count + 1 and puff.visible and puff.global_position.distance_to(place) < 0.0001,
					"spark on plate"):
				return false
		elif not _check(metal == count and team.pool.next.burst == slot, "no inferred metal"):
			return false
	return true


func _wall() -> bool:
	if not _check(not cover.is_empty(), "depth behind gate"):
		return false
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * 0.065
	shape.shape = box
	wall.add_child(shape)
	world.add_child(wall)
	wall.global_position = cover.at
	await physics_frame
	await physics_frame
	var skip := [team.player.get_rid()]
	var before := impacts
	var gate := team.game.ray(start, cover.end, skip)
	if not _check(gate.get("collider") == cover.shooter and not team.point(start, cover.end, false), "inner wall"):
		return false
	wall.global_position = start.lerp(cover.at, 0.5)
	await physics_frame
	await physics_frame
	gate = team.game.ray(start, cover.end, skip)
	if not _check(gate.get("collider") == wall and not team.point(start, cover.end, false), "outer wall"):
		return false
	wall.free()
	await physics_frame
	team.game.modal = "pause"
	if not _check(not team.point(start, cover.end, true), "modal pause"):
		return false
	team.game.modal = ""
	if not _check(impacts == before and team.point(start, cover.end, true), "uncovered"):
		return false
	return _check(impacts == before + 1, "only one response")


func _run() -> void:
	var ok := _check(_setup(), "attach")
	await physics_frame
	await physics_frame
	if ok:
		for i in team.guns.size():
			if not _test(i):
				ok = false
				break
	if ok:
		ok = await _wall()
	if ok:
		ok = _check(team.reset() and not team.point(start, start, false) and
				not team.point(start, Vector3(NAN, 0, 0), true), "invalid ray")
		for group: Array in team.pool.bursts:
			ok = ok and _check(not group[0].visible, "clear old sparks")
	team.close()
	world.free()
	await process_frame
	if ok and _check(not team.surface.ready and team.surface.masks.is_empty() and
			team.surface.rigid.is_empty(), "release"):
		print("PASS equipped contact | checks=%d rays=%d events=%d metal=%d" % [checks, rays, impacts, metal])
		quit(0)
	else:
		push_error("Equipped contact interrupted after %d checks, %d rays" % [checks, rays])
		quit(1)
