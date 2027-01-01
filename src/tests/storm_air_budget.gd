extends SceneTree

# Actual StormAir nodes and authored populations, isolated from campaign/clock.
# godot --headless --rendering-method gl_compatibility --path src -s res://tests/storm_air_budget.gd
class FixtureGame extends RefCounted:
	var front: Front
	var cover_stacks: Array = []

class FixtureStorm extends RefCounted:
	var game: FixtureGame

var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("STORM_AIR_BUDGET ", "PASS " if ok else "FAIL ", label)
	if ok:
		passed += 1
	else:
		failed += 1


func run() -> void:
	var prior := GameSettings.book.duplicate(true)
	# active Front, saved options quality, expected Low; -1 means no Front.
	for row in [[0,2,true],[1,0,false],[2,0,false],[-1,0,true],[-1,1,false],[-1,2,false]]:
		var session := FixtureGame.new()
		if row[0]>=0:
			session.front = Front.new()
			session.front.level = row[0]
		GameSettings.book.quality = float(row[1])
		var options := GameSettings.book.duplicate(true)
		var owner := FixtureStorm.new()
		owner.game = session
		var air := StormAir.new(owner)
		air.process_mode = Node.PROCESS_MODE_DISABLED
		root.add_child(air)
		var low: bool = row[2]
		var works := air.cheap==low and air.grit.amount==(160 if low else 620) and air.skim.amount==(26 if low else 90) and air.weeds.multimesh.instance_count==(4 if low else 9)
		works = works and air.rolling.size()==air.weeds.multimesh.instance_count and is_equal_approx(air.grit.lifetime,.55) and is_equal_approx(air.skim.lifetime,2.2)
		works = works and not air.grit.emitting and not air.skim.emitting and air.grit.draw_pass_1!=null and air.skim.draw_pass_1!=null and GameSettings.book==options and (not is_instance_valid(session.front) or session.front.level==row[0])
		check(works,"active=%d saved=%d low=%s grit=%d skim=%d weeds=%d" % [row[0],row[1],air.cheap,air.grit.amount,air.skim.amount,air.weeds.multimesh.instance_count])
		air.free()
		if is_instance_valid(session.front):
			session.front.free()
	GameSettings.book = prior.duplicate(true)
	check(GameSettings.book==prior,"no settings or campaign state changes")
	print("STORM_AIR_BUDGET_RESULT passed=%d failed=%d" % [passed,failed])
	quit(1 if failed else 0)
