extends SceneTree

# Real Weather/StormLand deposit lifecycle without gameplay/save/clock advances.
# godot --headless --rendering-method gl_compatibility --path src -s res://tests/storm_dust_restore.gd
class FixtureStory extends RefCounted:
	var marked := false
	func has(id: String) -> bool:
		return marked and id==Weather.MARK
	func at(_quest: String, _stage: String) -> bool:
		return false

class FixtureGame extends RefCounted:
	var cover_stacks: Array = []
	var story := FixtureStory.new()

var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("STORM_DUST_RESTORE ", "PASS " if ok else "FAIL ", label)
	if ok:
		passed += 1
	else:
		failed += 1


func visible_dust(land: StormLand, level: float) -> bool:
	if land.coats.size()!=2 or not land.banks.visible or not is_equal_approx(land.banks.scale.y,level):
		return false
	for coat in land.coats:
		if not coat.visible or not is_equal_approx(coat.albedo_mix,level*.92):
			return false
	return true


func hidden_dust(land: StormLand) -> bool:
	if land.coats.size()!=2 or land.banks.visible:
		return false
	for coat in land.coats:
		if coat.visible or not is_zero_approx(coat.albedo_mix):
			return false
	return true


func drop_litter(land: StormLand) -> MeshInstance3D:
	var sample := MeshInstance3D.new()
	sample.mesh = StormKit.sheet()
	root.add_child(sample)
	land.keep(sample)
	return sample


func run() -> void:
	var game := FixtureGame.new()
	var weather := Weather.new(game)
	# Detached Weather avoids campaign timers/signals; actual land nodes
	# enter a real SceneTree and run their own existing ready/visual code.
	var land := StormLand.new(weather)
	weather.land = land
	root.add_child(land)
	weather.dust = .9
	land.show_dust(weather.dust,true)
	var tin := drop_litter(land)
	check(visible_dust(land,.9) and tin.get_parent()==land.litter and tin.mesh!=null,"real prior sandbanks, coatings and litter exist")
	weather.settle(true)
	check(is_equal_approx(weather.dust,.9) and visible_dust(land,.9) and not tin.is_queued_for_deletion(),"ordinary natural settle keeps existing dust and litter")
	weather.restored()
	check(is_zero_approx(weather.dust) and hidden_dust(land) and tin.is_queued_for_deletion() and weather.owed<0.,"clean save restore hides old coats/banks and retires historical litter")
	for frame in 3:
		await process_frame
		if not is_instance_valid(tin):
			break
	check(not is_instance_valid(tin) and land.litter.get_child_count()==0,"retired litter actually freed from native tree")
	weather.dust = .8
	land.show_dust(weather.dust,true)
	var prior_tin := drop_litter(land)
	game.story.marked = true
	weather.restored()
	check(is_equal_approx(weather.dust,.7) and visible_dust(land,.7) and prior_tin.is_queued_for_deletion(),"marked save restores exact existing .7 dust and clears old transient litter")
	weather.settle(false)
	check(is_zero_approx(weather.dust) and hidden_dust(land) and game.story.marked and weather.phase==Weather.Phase.CALM and is_zero_approx(weather.clock) and weather.parts.is_empty(),"explicit clear is idempotent and does not alter mark or clock state")
	land.queue_free()
	weather.free()
	await process_frame
	print("STORM_DUST_RESTORE_RESULT passed=%d failed=%d" % [passed,failed])
	quit(1 if failed else 0)
