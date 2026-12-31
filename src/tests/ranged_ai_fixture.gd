extends RefCounted

# Isolate the sight tests above the bystanders' daily paths. Keep the live
# session's actors and Jolt rays, and drive each brain separately so a body
# can cross on the exact tick of release. The approach test runs at grade.
const POST := Vector3(0,12.003,14)
const TARGET := Vector3(0,12.003,26)
const SCREEN := Vector3(0,13.5,20)


static func block(game, at: Vector3, size: Vector3) -> StaticBody3D:
	var prop := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	prop.add_child(shape)
	prop.position = at
	game.add_child(prop)
	return prop


static func enlist(game, squad: Squad, kind: String, at: Vector3):
	var enemy: CharacterBody3D = game.spawn_enemy(kind,at)
	enemy.rotation.y = PI
	var brain = enemy.get_node("Brain")
	squad.enlist(brain)
	return brain


static func tick(brain, count := 1) -> void:
	for i in count:
		brain.squad.tick()
		brain.act()
		await brain.game.get_tree().physics_frame


static func clear_squad(game, squad: Squad) -> void:
	for brain in squad.brains:
		game.targets.erase(brain.actor)
		brain.actor.free()
	Slugs.of(game).clear()


static func warning(brain) -> bool:
	return is_instance_valid(brain.ploy.glint) and brain.ploy.glint.visible
