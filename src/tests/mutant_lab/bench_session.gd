extends "res://gameplay/session.gd"
## Only the combat contracts used by the isolated lab. No world loading, demo
## spawn, saves or global singleton changes. The FPS controller is a sibling.

class Parked:
	extends StaticBody3D

	var driving := false


var opponent: Dictionary
var effects: Dictionary


func _ready() -> void:
	set_physics_process(false)
	player = get_parent().get_node("Player")
	# The lab does not spawn a vehicle. Some session variants expect a
	# physics RID for the target's collision exception on terminal damage.
	car = Parked.new()
	car.collision_layer = 0
	car.collision_mask = 0
	add_child(car)
	progress.setup(data("perks/perks").perks)
	for candidate in data("enemies/enemies").enemies:
		enemies[candidate.id] = candidate
	# Existing ranged NPC balance values only. Visuals come from the verified wearer.
	opponent = enemies.security_bot
	effects = data("weapons/feel").weapons


static func _dispose(helper: Variant, fields: Array) -> void:
	if not helper is Node or not is_instance_valid(helper) or helper.get_parent():
		return
	for name in fields:
		if name in helper:
			var part = helper.get(name)
			if part is Node and is_instance_valid(part) and not part.get_parent():
				part.free()
	helper.free()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# Only the session's own initializers run. A source checkout may
		# allocate extra UI nodes before it would normally mount them.
		_dispose(sounds, [])
		_dispose(shake, [])
		if &"wrist" in self:
			_dispose(get(&"wrist"), [&"tube", &"page", &"sound"])
		if &"news" in self:
			_dispose(get(&"news"), [&"art"])
