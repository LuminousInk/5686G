extends "res://tests/mutant_lab/post_fire.gd"
## Order and impact hooks for stationary posts. The host owns target selection
## and damage. All transitions pass through a measured, loadout-specific hold.

const Tracks = preload("res://tests/mutant_lab/post_tracks.gd")
const MOTION_FORMAT := "mutant-lab-post-motion-1"
var layers: Array[Tracks] = []


static func sheets(data: Dictionary) -> Dictionary:
	if data.size() != 3 or not data.get("format") is String or data.format != MOTION_FORMAT:
		return {}
	if not Source._reference(data.get("fire")) or not data.get("sets") is Array:
		return {}
	var result := {}
	for sheet in data.sets:
		if not Tracks.valid(sheet) or result.has(sheet.stance):
			return {}
		result[sheet.stance] = sheet
	return result


func _load(encounter: Dictionary) -> bool:
	var doc := Take.read(encounter.path, encounter.sha256)
	var available := sheets(doc)
	if available.is_empty() or not super._load(doc.fire):
		return false
	var used := {}
	for i in cast.items.size():
		var item := cast.items[i]
		if not available.has(item.stance_pin):
			return false
		var track := Tracks.new()
		if not track.attach(item, available[item.stance_pin], i in braced, i, cast.items.size()):
			return false
		layers.append(track)
		used[item.stance_pin] = true
	return used.size() == available.size()


func _stand() -> bool:
	if not super._stand():
		return false
	for i in guns.size():
		guns[i].reaction = layers[i].impact
		layers[i].muzzle = guns[i].gear.emitter.global_transform
	return true


func _sight(i: int) -> Transform3D:
	# Check the neutral line first, then verify again after the actual return.
	return layers[i].muzzle


func order(i: int) -> bool:
	if i < 0 or i >= layers.size() or layers[i].engaged or layers[i].returning:
		return false
	if not super.order(i):
		return false
	layers[i].recall(0)
	return true


func respond(i: int, strong: bool) -> bool:
	if not ready or i < 0 or i >= layers.size() or not is_instance_valid(game):
		return false
	if not is_instance_valid(game.player) or not game.player.is_inside_tree() or not layout.current():
		return false
	if game.hp <= 0 or not game.modal.is_empty() or game.get_tree().paused or not _planted(i):
		return false
	var track := layers[i]
	if not track.impact.intact() or not track.idle.intact() or guns[i].state == &"defeat":
		return false
	if track.engaged:
		if not guns[i].react(strong):
			return false
	else:
		track.recall(2 if strong else 1)
	if i == active:
		trigger = false
	return true


func _engage(i: int) -> bool:
	var track := layers[i]
	var gun := guns[i]
	gun.tick = ticks
	if track.demand > 0:
		return gun.react(track.demand == 2)
	# An obstacle or dodge during the return cancels the queued order.
	if active != i:
		return false
	active = -1
	trigger = false
	var live := gun.gear.emitter.global_transform
	if live.origin.distance_to(track.muzzle.origin) > 0.0001 or \
			live.basis.z.normalized().dot(track.muzzle.basis.z.normalized()) < 0.99999:
		return false
	if not super.order(i):
		track.resume(ticks)
	return true


func _perform(i: int, eye: Camera3D) -> bool:
	var track := layers[i]
	var distance := _distance(i, eye)
	if track.returning:
		if not track.retract(ticks * STEP, distance):
			return false
		return track.returning or _engage(i)
	if not track.engaged:
		return track.idle.cycle(ticks, ticks * STEP, distance, track.offset)
	if active == i:
		if not _advance(i):
			return false
	elif not guns[i].advance(false):
		return false
	var gun := guns[i]
	if gun.state == &"idle" and gun.rounds > 0 and (not gun.gear.rotor or gun.gear.rotor.drive == 0.0):
		track.resume(ticks)
	return true


func close() -> void:
	for track in layers:
		track.close()
	layers.clear()
	super.close()
