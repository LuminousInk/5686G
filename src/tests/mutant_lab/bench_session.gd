extends "res://gameplay/session.gd"
## Only the combat contracts used by the isolated lab. No world loading, demo
## spawn, saves or global singleton changes. The FPS controller is a sibling.

var opponent: Dictionary
var effects: Dictionary


func _ready() -> void:
	set_physics_process(false)
	player = get_parent().get_node("Player")
	car = {"driving": false}
	progress.setup(data("perks/perks").perks)
	for candidate in data("enemies/enemies").enemies:
		enemies[candidate.id] = candidate
	# Existing ranged NPC balance values only. Visuals come from the verified wearer.
	opponent = enemies.security_bot
	effects = data("weapons/feel").weapons


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# Session allocates these two nodes before its normal world bootstrap.
		# Only dispose helpers that never acquired a parent in this lab.
		for helper in [sounds, shake]:
			if is_instance_valid(helper) and not helper.get_parent():
				helper.free()
