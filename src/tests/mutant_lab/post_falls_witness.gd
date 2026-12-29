extends "res://tests/mutant_lab/post_duel_witness.gd"
## Host fires real session rounds. Keep stepping every defeated post through
## the complete arm release, ground contacts, pause, obstruction and rest.

const Down = preload("res://tests/mutant_lab/post_falls.gd")
const MILESTONES := [&"release", &"equipment_floor", &"body_floor"]
const FOLEY := ["kit.release", "kit.ground", "body.ground"]
const CLIPS := ["strap", "drop", "fall"]
var posts := Down.new()
var marks := {}
var audible := 0
var settled := 0


func _init() -> void:
	duel = posts
	posts.landed.connect(_landed)


func _landed(i: int, event: StringName, at: Vector3) -> void:
	var entry := posts.entries[i]
	var track := entry.track
	var key := MILESTONES.find(event)
	if not _test(key >= 0 and at.is_finite() and i == shooting, "known landing event"):
		return
	var wanted: int = [track.release, track.impact, track.landing][key]
	_test(entry.tick >= wanted and entry.tick - wanted < track.STRIDE, "first eligible tick")
	_test(not marks.has(key) and key == marks.size(), "once and in order")
	_test(posts.roster.rows[i].stopped and posts.guns[i].state == &"defeat", "after session removal")
	if key > 0:
		_test(absf(at.y - posts.layout.roots[i].y) < 0.001, "projected floor")
	if key == 1 and track.ground.is_finite():
		var actual := track.gear.wearer.visual.global_transform * track.ground
		_test(at.distance_to(actual) <= 0.0032, "measured metal contact")
	marks[key] = [posts.ticks, at]


func _sound(tick: int, i: int, slot: String, clip: String, at: Vector3, speed: float) -> void:
	super._sound(tick, i, slot, clip, at, speed)
	var key := FOLEY.find(slot)
	if key >= 0:
		_test(i == shooting and clip == CLIPS[key] and key == audible, "landing voice")
		_test(marks.has(key) and marks[key][0] == tick and marks[key][1] == at, "spatial cue on time")
		audible += 1


func _pause(i: int) -> bool:
	var entry := posts.entries[i]
	var player := posts.game.player
	var tree := player.get_tree()
	var tick := posts.ticks
	var held := entry.track.gear.carrier.global_transform
	var phase := entry.tick
	tree.paused = true
	var ok := posts.step() and posts.ticks == tick and not posts.order(i)
	tree.paused = false
	if not _test(ok and entry.tick == phase and (not posts.sound or posts.sound.paused), "paused fall"):
		return false
	# Step into the landing zone with the disposable host player. This must
	# stall the visual only. The removed target cannot be restored or rewarded.
	var original := player.global_transform
	player.global_position = posts.layout.roots[i] - 1.4 * posts.layout.axes[i] + Vector3.UP * 0.09
	ok = await _wait_ticks(2)
	player.global_transform = original
	if not _test(ok and entry.waiting and phase == entry.tick, "occupied landing"):
		return false
	if not _test(held.is_equal_approx(entry.track.gear.carrier.global_transform), "held while blocked"):
		return false
	if not await _wait_ticks(1):
		return false
	return _test(not entry.waiting and entry.tick == phase + entry.track.STRIDE, "exact resume")


func _one(i: int) -> bool:
	marks.clear()
	audible = 0
	if not await super._one(i):
		return false
	return await _landing_case(i)


func _landing_case(i: int) -> bool:
	var entry := posts.entries[i]
	if not _test(entry and not entry.settled and entry.tick > 0, "interrupted and falling"):
		return false
	var xp: int = posts.game.progress.xp
	var received_count := hits
	if not await _pause(i):
		return false
	for tick in 100:
		if entry.settled:
			break
		if not await _wait_ticks(1):
			return false
	if not _test(entry.settled and entry.tick == entry.track.duration, "complete landing"):
		return false
	var gear := entry.track.gear
	var final := gear.carrier.global_transform
	if not await _wait_ticks(4):
		return false
	_test(entry.track.parts.whole == (i in posts.braced), "matched release type")
	_test(gear.carrier.global_transform.is_equal_approx(final) and not gear.wearer.heat.holder.visible, "settled prop")
	_test(marks.size() == 3 and (not posts.sound or audible == 3), "all cues once")
	_test(posts.game.progress.xp == xp and hits == received_count and not posts.order(i), "no extra shot or XP")
	settled += 1
	return failures.is_empty()


func _drill() -> bool:
	var ok := await super._drill()
	print("Post falls | settled=", settled, " intact=", posts.braced.size(), " checks=", checks, " failures=", failures)
	return ok and settled == posts.guns.size()
