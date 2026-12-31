extends "res://tests/mutant_lab/terminal_line.gd"
## The group drill can read the same private encounter as the solo scene.
## Only the landing and equipped idle are used here. Keep legacy set inputs.

const Encounter = preload("res://tests/mutant_lab/clash_line.gd")
const Guards = preload("res://tests/mutant_lab/guard_set.gd")
var guards := Guards.new()
var posts: Array[Post] = []
var lead := 0


class Post:
	var occupied := true
	var left := 0
	var total := 0
	var offset := 0

	func start(frames: int) -> void:
		total = frames
		left = frames
		occupied = frames > 0

	func brace(guard: Guards.Track) -> void:
		# A second hit can upgrade the queued reaction. Keep the current
		# return moving instead of starting its easing curve over.
		if occupied and left == 0:
			start(guard.begin_return())


func open(parent: Node3D, path: String, pin: String) -> bool:
	if is_instance_valid(stage):
		return false
	var data := Take.read(path, pin)
	if data.get("format") != Encounter.PLAN:
		return super.open(parent, path, pin)
	if not Encounter.paired(data):
		issue = "Check the private encounter references."
		return false
	if not super.open(parent, data.landing.path, data.landing.sha256):
		return false
	if data.has("guard") and (not guards.mount(arsenal, data.guard) or not _restore()):
		issue = "The waiting poses do not match the formation."
		close()
		return false
	return true


func _restore() -> bool:
	posts.clear()
	lead = 0
	for track in guards.tracks:
		posts.append(Post.new())
	return guards.restore(player)


func reset() -> bool:
	return super.reset() and (not guards.ready or _restore())


func _delay(i: int) -> int:
	return lead + super._delay(i)


func _distance(i: int) -> float:
	return player.global_position.distance_to(shooters[i].global_position)


func _longest(index: int) -> int:
	var count := 0
	for i in posts.size():
		if _listed(i, index) and posts[i].occupied:
			count = maxi(count, guards.tracks[i].steps_to_hold())
	return count


func start(action: StringName, index := -1) -> bool:
	if not guards.ready:
		return super.start(action, index)
	if mode != &"ready":
		return false
	lead = _longest(index)
	if not super.start(action, index):
		lead = 0
		return false
	# The stride has primed its first pose. Restore the current frame of
	# each chosen actor until the group reaches the common hand position.
	for i in posts.size():
		var post := posts[i]
		if _chosen(i) and post.occupied:
			guards.tracks[i].begin_return()
			post.start(lead)
			if lead and not guards.tracks[i].return_to_hold(0.0, guns[i].tick * STEP, _distance(i)):
				return _lost(i)
	return true


func order(index := -1) -> bool:
	if not super.order(index):
		return false
	# A later command may add a shooter left at the starting line. Wait
	# for every selected grip before starting the synchronized countdown.
	var count := _longest(index)
	for i in posts.size():
		if _listed(i, index):
			pending[i] += count
			if posts[i].occupied:
				guards.tracks[i].begin_return()
				posts[i].start(count)
	return true


func respond(index: int, strong: bool) -> bool:
	if not super.respond(index, strong):
		return false
	if guards.ready:
		posts[index].brace(guards.tracks[index])
	return true


func _stop(i: int) -> void:
	super._stop(i)
	if guards.ready and posts[i].occupied:
		var guard := guards.tracks[i]
		entries[i].from_guard(guard, guard.steps_to_hold())
		posts[i].start(0)


func _return(i: int) -> bool:
	var gun := guns[i]
	var post := posts[i]
	post.left -= 1
	gun.tick += 1
	gun.elapsed += 1
	if pending[i] > 0:
		pending[i] -= 1
	if not guards.tracks[i].return_to_hold(1.0 - float(post.left) / post.total, gun.tick * STEP, _distance(i)):
		return false
	if not post.left:
		post.occupied = false
		if _moving() and _chosen(i):
			var stride := walks[i] if mode == &"patrol" else runs[i]
			stride.motion.begin()
		else:
			gun.gear.stance.begin()
	return true


func _cycle(i: int) -> bool:
	var gun := guns[i]
	var post := posts[i]
	var track := guards.tracks[i]
	if not post.occupied:
		# Re-enter from the hold after recovery instead of snapping to the
		# initial offset. The period is measured in 480 Hz subframes.
		track.motion.begin()
		post.offset = track.seed + gun.tick * track.rate
		post.occupied = true
	gun.tick += 1
	gun.elapsed += 1
	return track.cycle(gun.tick, gun.tick * STEP, _distance(i), post.offset)


func _advance(i: int) -> bool:
	if not guards.ready or receivers[i].stopped:
		return super._advance(i)
	var gun := guns[i]
	if receivers[i].waiting and mode in [&"ready", &"arrived"]:
		if not _react(i):
			return false
	var hold := mode in [&"ready", &"arrived"] or not _chosen(i)
	if not posts[i].left and (not hold or gun.state != &"idle" or not gun.rounds or pending[i] >= 0 or gun.cooldown):
		return super._advance(i)
	if mode in [&"aim", &"arrived"] and gun.state == &"idle":
		_track_player(i)
	if gun.gear.rotor:
		gun.gear.rotor.step(false)
	if posts[i].left > 0:
		return _return(i)
	return _cycle(i)


func step(axis := 0.0) -> bool:
	# Check the last row before the first is allowed to fire.
	if active and guards.ready:
		for i in guns.size():
			var player_node := guards.tracks[i].motion.player
			if not is_instance_valid(player_node) or not player_node.is_inside_tree():
				return _lost(i)
	return super.step(axis)


func close() -> void:
	posts.clear()
	guards.close()
	super.close()
