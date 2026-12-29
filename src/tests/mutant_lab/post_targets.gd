extends RefCounted
## Register only freshly built lab bodies with the real session. Each row
## borrows the same stats as its firing controller. Removing the row must
## leave the host dictionary entries, target order and save data intact.

const Health = preload("res://tests/mutant_lab/health_line.gd")
const Held = preload("res://tests/mutant_lab/held.gd")
const Session = preload("res://gameplay/session.gd")
const Query = preload("res://tests/mutant_lab/skin_query.gd")

class Row:
	var id: String
	var body: CharacterBody3D
	var brain: Health.Receiver
	var profile: Dictionary
	var headroom := 0.0
	var hit := 0
	var lethal := false
	var stopped := false

var game: Session
var rows: Array[Row] = []
var heights := {}


static func measure(gear: Held, skin: Query) -> float:
	# Run once per unique loaded stance before the idle starts. Measure skin
	# in visual space. Hats, spikes, flames and gun parts add no hit area.
	var wearer := gear.wearer
	if not skin.reuse(wearer.visual, wearer.actor.skeleton, wearer.display.meshes) or not skin.refresh():
		return 0.0
	var high := -INF
	for group in skin.groups:
		if skin.bounds_for(group).end.y <= high:
			continue
		for index in range(group.first, group.end):
			var batch := skin.batches[index]
			if skin.bounds_for(batch).end.y <= high:
				continue
			for j in range(batch.first, batch.end):
				var point := skin.point(skin.corners[j])
				if not point.is_finite():
					return 0.0
				high = maxf(high, point.y)
	return high


func register(host: Session, bodies: Array[CharacterBody3D], items: Array[Held], limit: float, skin: Query) -> bool:
	if game or not is_instance_valid(host) or bodies.size() != items.size() or items.is_empty():
		return false
	game = host
	for i in items.size():
		if not _add(bodies[i], items[i], limit, skin):
			close()
			return false
	return true


func _add(body: CharacterBody3D, gear: Held, limit: float, skin: Query) -> bool:
	if not is_instance_valid(body) or not body.is_inside_tree() or body in game.targets:
		return false
	if body.has_meta("enemy") or body.has_meta("unique_sector") or body.get_node_or_null("Brain"):
		return false
	if not gear or not gear.intact() or body.get_parent() != gear.wearer.body:
		return false
	var collider := body.get_child(0) as CollisionShape3D
	if not collider or not collider.shape is CapsuleShape3D:
		return false
	var row := Row.new()
	row.body = body
	var id := "lab_mutant_" + str(body.get_instance_id())
	if id in game.enemies or not game.enemies.has("security_bot"):
		return false
	row.id = id
	row.profile = game.enemies.security_bot.duplicate(true)
	row.profile.id = id
	row.profile.name = gear.wearer.label
	if not heights.has(gear.stance_pin):
		heights[gear.stance_pin] = measure(gear, skin)
	var height: float = heights[gear.stance_pin] + gear.wearer.fit.lift
	var capsule := collider.shape as CapsuleShape3D
	if not is_finite(height) or height < capsule.radius * 2 or height > limit:
		return false
	row.headroom = height
	capsule.height = height
	collider.position.y = height * 0.5
	row.brain = Health.Receiver.new()
	row.brain.name = "Brain"
	row.brain.layer = body.collision_layer
	body.add_child(row.brain)
	row.brain.injured.connect(_take_hit.bind(rows.size()))
	body.set_meta("enemy", id)
	body.set_meta("hp", int(row.profile.max_hp))
	body.set_meta("state", "idle")
	game.enemies[id] = row.profile
	game.targets.append(body)
	# Unlink while the actor is still a valid Object, including when the
	# host removes a lab body between physics steps.
	body.tree_exiting.connect(_leaving.bind(rows.size()))
	rows.append(row)
	return true


func _take_hit(hp: int, i: int) -> void:
	# Called inside GameSession.hurt, before its XP and collision bookkeeping.
	# Consume at the next lab tick. Never write HP, ammo, progress or deltas here.
	var row := rows[i]
	if row.lethal:
		return
	row.lethal = hp <= 0
	var strength := 2 if hp * 2 <= int(row.profile.max_hp) else 1
	row.hit = maxi(row.hit, strength)


func intact(i: int) -> bool:
	if i < 0 or i >= rows.size() or not is_instance_valid(game):
		return false
	var row := rows[i]
	var actor := row.body
	if not is_instance_valid(actor) or actor.is_queued_for_deletion() or not actor.is_inside_tree():
		return false
	if not is_instance_valid(row.brain) or row.brain.is_queued_for_deletion() or actor.get_node_or_null("Brain") != row.brain:
		return false
	if actor.get_meta("enemy", "") != row.id or not is_same(game.enemies.get(row.id), row.profile):
		return false
	if row.profile.get("id") != row.id or actor.has_meta("unique_sector"):
		return false
	if row.lethal:
		return actor not in game.targets and actor.collision_layer == 0 and actor.get_meta("hp", -1) == 0
	return actor in game.targets and actor.collision_layer == row.brain.layer and actor.get_meta("hp", 0) > 0


func _leaving(i: int) -> void:
	var row := rows[i]
	if not is_instance_valid(game):
		return
	if is_instance_valid(row.body):
		game.targets.erase(row.body)
	if is_same(game.enemies.get(row.id), row.profile):
		game.enemies.erase(row.id)


func close() -> void:
	for i in rows.size():
		var row := rows[i]
		if is_instance_valid(row.body) and row.body.tree_exiting.is_connected(_leaving.bind(i)):
			row.body.tree_exiting.disconnect(_leaving.bind(i))
		_leaving(i)
		if is_instance_valid(row.brain):
			row.brain.free()
	rows.clear()
	heights.clear()
	game = null
