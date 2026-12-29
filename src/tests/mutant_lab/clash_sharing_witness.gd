extends "res://tests/mutant_lab/clash_witness.gd"
## Match actual animation resources across a private roster. No input,
## scene, computed take or reference clip is persisted by the table.

const Cast = preload("res://tests/mutant_lab/cast.gd")
const Bridge = preload("res://tests/mutant_lab/pose_bridge.gd")
var players := 0
var clips := 0
var reused := 0
var evaluated := 0
var stored := 0
var pool_ref: WeakRef
var resource_ref: WeakRef


func _inspect() -> bool:
	var pool := team.arsenal.items[0].wearer.actor.clips
	if not pool or not team.guards.ready:
		return false
	pool_ref = weakref(pool)
	resource_ref = weakref(team.guards.tracks[0].motion.animation)
	var by_clip := {}
	var distinct := {}
	var rigs := {}
	for record in pool.records.values():
		var count := 0
		var asset: Animation = record.animation
		for i in asset.get_track_count():
			count += asset.track_get_key_count(i)
		if not count or by_clip.has(asset):
			return false
		by_clip[asset] = count
		stored += count
	for gear in team.arsenal.items:
		var wearer := gear.wearer
		var actor := wearer.actor
		if not _check(actor.clips == pool and not rigs.has(actor.skeleton) and wearer._showing_detail(), "rig identity"):
			return false
		rigs[actor.skeleton] = true
		for player: AnimationPlayer in wearer.visual.find_children("*", "AnimationPlayer", true, false):
			if player == actor.animator:
				continue
			var names := player.get_animation_list()
			if names.size() != 1:
				return false
			var asset := player.get_animation(names[0])
			if not by_clip.has(asset):
				return false
			distinct[asset] = true
			players += 1
			evaluated += by_clip[asset]
	clips = distinct.size()
	reused = pool.hits
	return _check(clips == pool.records.size() and reused > 0 and clips + reused == players and
			stored < evaluated, "repeated data")


func _independent() -> bool:
	var first := team.guards.tracks[0]
	var second := team.guards.tracks[1]
	if not _check(first.motion.animation == second.motion.animation and first.motion.player != second.motion.player and
			first.motion.skin != second.motion.skin and first.motion.rig != second.motion.rig, "independent players"):
		return false
	var before := Bridge.capture(second.motion.rig)
	var time := second.motion.player.current_animation_position
	var first_time := first.motion.player.current_animation_position
	if not first.pose(0.47, 0.47, 4):
		return false
	if not _check(first_time != first.motion.player.current_animation_position and
			second.motion.player.current_animation_position == time and Bridge.matches(second.motion.rig, before),
			"independent sample"):
		return false
	return team.reset()


func _controls() -> bool:
	var args := OS.get_cmdline_user_args()
	var plan := Take.read(args[0], args[1])
	var row: Dictionary = plan.guard.take
	var wearer := team.arsenal.items[0].wearer
	var actor := wearer.actor
	var pool := actor.clips
	var original := pool.hits
	var rig := actor.skeleton
	var skin := actor.meshes[0].skin
	var pin := actor.source_digest
	var path: String = row.path
	var digest: String = row.sha256
	if not _check(not Take.new().prepare(wearer.visual, actor, args[0], digest), "wrong bytes on cache hit"):
		return false
	if not _check(not Take.new().prepare(wearer.body, actor, path, digest), "changed relative path"):
		return false
	if not _check(not pool.accepts(wearer.visual, rig, skin, "0".repeat(64)), "changed source"):
		return false
	var altered := skin.duplicate() as Skin
	altered.set_bind_bone(0, altered.get_bind_bone(0) + 1)
	if not _check(not pool.accepts(wearer.visual, rig, altered, pin), "changed joint"):
		return false
	altered.set_bind_bone(0, skin.get_bind_bone(0))
	altered.set_bind_pose(0, skin.get_bind_pose(0).translated(Vector3.UP))
	if not _check(not pool.accepts(wearer.visual, rig, altered, pin) and pool.hits == original, "changed bind"):
		return false
	var clip := Take.new()
	if not _check(clip.prepare(wearer.visual, actor, path, digest) and pool.hits == original + 1, "repeat input"):
		return false
	# A separate unpooled preparation must match the shared pose channels.
	var separate := Cast.new()
	separate.animator = actor.animator
	separate.skeleton = rig
	separate.meshes = actor.meshes
	separate.source_digest = pin
	var fresh := Take.new()
	if not fresh.prepare(wearer.visual, separate, path, digest):
		return false
	if not _check(_same(clip.animation, fresh.animation), "fresh compilation"):
		return false
	var probe := Cast.Clips.Clip.new()
	probe.reference = clip.reference
	probe.animation = fresh.animation
	var isolated := Cast.Clips.new()
	isolated.keep(digest, probe, actor.animator)
	fresh.animation.length *= 0.5
	return _check(not probe.valid(actor.animator) and pool.records[digest].valid(actor.animator), "edited copy")


static func _same(a: Animation, b: Animation) -> bool:
	if a == b or a.get_track_count() != b.get_track_count() or a.length != b.length or a.step != b.step:
		return false
	for i in a.get_track_count():
		if a.track_get_type(i) != b.track_get_type(i) or a.track_get_path(i) != b.track_get_path(i) or \
				a.track_get_key_count(i) != b.track_get_key_count(i):
			return false
		for k in a.track_get_key_count(i):
			if a.track_get_key_value(i, k) != b.track_get_key_value(i, k) or \
					a.track_get_key_time(i, k) != b.track_get_key_time(i, k):
				return false
	return true


func _run() -> void:
	var ok := _open() and _inspect() and _independent() and _controls()
	team.close()
	level.free()
	await process_frame
	if ok:
		ok = _check(not pool_ref.get_ref() and not resource_ref.get_ref(), "release after close")
	var result := "checks=%d players=%d clips=%d reused=%d keys=%d stored=%d" % [
			checks, players, clips, reused, evaluated, stored]
	if ok:
		print("PASS shared takes | ", result)
	else:
		push_error("Shared take check interrupted " + result)
	quit(0 if ok else 1)
