extends RefCounted
## Run on an isolated, loaded world at a physics boundary. The caller
## supplies the owner's live route list and any approved layer roots.
const Watch = preload("res://tests/mutant_lab/outdoor_watch.gd")
const Layout = preload("res://tests/mutant_lab/post_layout.gd")
const Ground = preload("res://tests/mutant_lab/post_ground.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const Session = preload("res://gameplay/session.gd")
var team := Watch.new()
var checks := 0
var failures := PackedStringArray()


func _test(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
	return ok


func _bad_inputs(host: Session, plan: Dictionary, layers: Array) -> void:
	for change in [
		["anchor", "../world"],
		["offset", [INF, 0]],
		["offset", [99, 0]],
		["facing", [0, 0]],
		["facing", [0, "1"]],
		["role", plan.posts[1].role],
		["loadout", plan.posts[1].loadout],
		["range", -1],
		["fallback", "other"]
	]:
		var sample := plan.duplicate(true)
		sample.posts[0][change[0]] = change[1]
		_test(not Layout.valid(sample), "reject " + change[0])
	var copy := plan.duplicate(true)
	copy.routes = [[[1, 2], [1, 2]]]
	_test(not Layout.valid(copy), "degenerate protected route")
	copy = plan.duplicate(true)
	copy.posts[0].anchor = "absent_" + plan.zone_sha256
	_test(not Layout.new().bind(host, copy, layers), "missing anchor")
	copy = plan.duplicate(true)
	copy.zone_sha256 = "0".repeat(64)
	_test(not Layout.new().bind(host, copy, layers), "sector revision")
	var node = host.corridor.sectors.loaded.get(plan.sector)
	_test(not Layout.new().bind(host, plan, layers + [node]), "duplicated live identities")
	if is_instance_valid(node):
		for child in node.get_children():
			if child.has_meta("resource_id") and child.has_meta("instance_id"):
				copy = plan.duplicate(true)
				copy.posts[0].anchor = child.get_meta("instance_id")
				var layout := Layout.new()
				_test(not layout.bind(host, copy, layers) and "permanent" in layout.reason, "salvage anchor")
				break


func _check_post(i: int) -> void:
	var body := team.bodies[i]
	var layout := team.layout
	var item := team.cast.items[i]
	var anchor := layout.anchors[i]
	var row: Dictionary = layout.entries[i]
	var gear_ok: bool = item.loadout_pin == row.loadout and row.role == item.wearer.label and item.intact()
	_test(gear_ok and item.emitter.is_visible_in_tree(), "role, grip and loadout")
	var position := anchor.global_position + Layout._xz(row.offset)
	position.y = layout.roots[i].y
	_test(position.distance_to(body.global_position) < 0.002, "anchored placement")
	_test(item.wearer.visual.global_basis.z.normalized().dot(layout.axes[i]) > 0.99999, "visual front")
	var ray := team.game.ray(layout.marks[i] + Layout.VIEW, layout.roots[i] + Layout.CHEST, [])
	_test(ray.get("collider") == body, "live player sightline")
	_test(body.collision_layer == 1 and not team.game.targets.has(body), "passive collider")
	var area := team.ground.areas[i]
	var middle := area.query.transform.origin
	var diagonal := (area.axis + area.query.transform.basis.x) * 16.0
	var a := middle - diagonal
	var b := middle + diagonal
	_test(not Ground.clear_routes(area, [[[a.x, a.z], [b.x, b.z]]]), "interior route crossing")
	_test(area.clear_path() and Ground.clear_routes(area, layout.routes), "landing after activation")
	var gun := team.guns[i]
	_test(gun.rounds == gun.capacity and gun.tick == 0 and gun.state == &"idle", "no spontaneous fire")


func run(host: Session, path: String, pin: String, layers: Array, protected_routes: Array) -> bool:
	var data := Take.read(path, pin)
	if not _test(Layout.valid(data), "pinned plan"):
		return false
	_bad_inputs(host, data, layers)
	var targets := host.targets.duplicate()
	var health := host.hp
	var xp: int = host.progress.xp
	var old := host.get_parent().get_children()
	_test(not team.deploy(host, path, "0".repeat(64), layers, protected_routes), "wrong plan digest")
	_test(not team.deploy(host, path, pin, layers, []), "changed protected paths")
	if not _test(team.deploy(host, path, pin, layers, protected_routes), "deployment " + team.issue):
		return false
	var stage := team.stage
	var actors := team.bodies.duplicate()
	var count := actors.size()
	var samples := team.ground.probes
	_test(samples == count * Ground.ACROSS * Ground.ALONG, "all support rays")
	_test(count == data.posts.size() and team.guns.size() == count, "complete armament")
	_test(not team.deploy(host, path, pin, layers, protected_routes) and stage == team.stage, "second deployment")
	for j in 61:
		await host.get_tree().physics_frame
		if not team.step():
			return _test(false, "step " + team.issue)
	for i in count:
		_check_post(i)
	_test(team.ticks == 61, "unpaused clock")
	# Invalidate our own receipt to simulate an anchor moving. Do not
	# manipulate the owner's prop or tell the session to restore a save.
	team.layout.rest[0] = Transform3D(Basis.IDENTITY, Vector3(1, 2, 3)) * team.layout.rest[0]
	_test(not team.step() and not team.ready, "close on stale anchor")
	team.close()
	_test(not is_instance_valid(stage) and host.get_parent().get_children() == old, "stage rollback")
	_test(actors.all(func(n): return not is_instance_valid(n)), "actor rollback")
	_test(host.targets == targets and host.hp == health and host.progress.xp == xp, "session ownership")
	print("Outdoor posts | bodies=", count, " support=", samples, " checks=", checks, " failures=", failures)
	return failures.is_empty()
