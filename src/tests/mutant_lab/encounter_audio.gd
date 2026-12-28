extends "res://tests/mutant_lab/range_mixer.gd"
## Listen only. The existing session and rays are the sole source of
## accepted contacts, spent rounds and player damage.

const Bank = preload("res://tests/mutant_lab/armor_sounds.gd")
const Targets = preload("res://tests/mutant_lab/terminal_line.gd")
var group: Targets


func attach(team: Targets) -> bool:
	if group or not team or not team.active or not team.game:
		return false
	var settings := team.game.data("audio/sfx_manifest")
	if not open(Bank.build(team.arsenal.patterns), settings):
		return false
	group = team
	team.cue.connect(_cue)
	team.shot.connect(_shot)
	team.contacted.connect(_counter)
	team.footfall.connect(_boot)
	return true


func _cue(i: int, event: StringName, at: Vector3) -> void:
	var type := group.arsenal.patterns[i]
	match event:
		&"windup":
			offer(i, "combat.turret_spinup", "warn/" + type, at, &"windup")
		&"combat.gunshot":
			offer(i, "combat.gunshot", "shot/" + type, at)
		&"combat.reload":
			offer(i, "combat.reload", "load", at, &"reload")
		&"sweep_warn":
			offer(i, "sweep.draw", "strap", at, &"sweep")
		&"sweep_hit":
			offer(i, "sweep.pass", "knock", at)
			offer(i, "round.received", "catch", at)
		&"sweep_miss":
			offer(i, "sweep.pass", "miss", at)
		&"release":
			offer(i, "kit.release", "strap", at)
		&"equipment_floor":
			offer(i, "kit.ground", "drop", at)
		&"body_floor":
			offer(i, "body.ground", "fall", at)


func _shot(i: int, _a: Vector3, end: Vector3, kind: String, hit: bool) -> void:
	if hit:
		offer(i, "round.received", "catch", end)
	elif kind in ["stone", "metal", "dirt", "wood"]:
		offer(i, "round.surface", kind, end)


func _counter(i: int, at: Vector3, _normal: Vector3, _surface: StringName, metal: bool) -> void:
	offer(i, "kit.contact", "plate" if metal else "knock", at)
	offer(i, "combat.hit_confirm", "tick", at)


func _boot(i: int, _side: String, at: Vector3) -> void:
	offer(i, "footstep.caliche", "boot", at)


func _active(event: Call) -> bool:
	return group.game.hp > 0 and group.guns[event.actor].state == event.state


func step() -> void:
	if not group or not group.active:
		reset()
		return
	freeze(not group.game.modal.is_empty())
	if paused:
		return
	var camera := get_viewport().get_camera_3d()
	var ear := camera.get_camera_transform().origin if camera else group.player.global_position
	flush(group.clock, ear, _active)
	for lane in voices:
		if lane.current and lane.current.state == &"reload":
			var gear := group.guns[lane.current.actor].gear
			lane.source.global_position = gear.emitter.global_position


func _exit_tree() -> void:
	reset()
	if group:
		group.cue.disconnect(_cue)
		group.shot.disconnect(_shot)
		group.contacted.disconnect(_counter)
		group.footfall.disconnect(_boot)
		group = null
