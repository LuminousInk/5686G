extends SceneTree
# The notice and the line at the top centre, against every button, on screens from a wide phone to a square tablet.
# XDG_DATA_HOME=$(mktemp -d) LONESTAR_FIRST_WATCH=0 LONESTAR_FRONT=1 LONESTAR_TOUCH=1 godot --headless --path src --fixed-fps 60 -s res://tests/top_line_clear.gd
const GLASS := [Vector2i(1560,720),Vector2i(1280,720),Vector2i(1152,720),Vector2i(1280,960),Vector2i(1280,1065),Vector2i(960,720)]
const NEWS := "Supplies in   ·   +12 Metal Scrap   +8 Wood Scrap   +48 Ammo   +2 Food   ·   Randy fixed: Arcwell (4)"
var game
var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print("PASS " if ok else "FAIL ",label)


func wait(frames: int) -> void:
	for i in frames:
		await physics_frame


# Where the letters are, not the box they were given.
func ink(id: String) -> Rect2:
	var label: Label = game.hud.labels[id]
	if not label.visible or label.text.is_empty():
		return Rect2()
	var span := HudArt.font().get_multiline_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,label.size.x,label.get_theme_font_size("font_size"))
	var spare := maxf(0,label.size.x-span.x)
	return Rect2(label.position+Vector2(spare*.5 if label.horizontal_alignment==HORIZONTAL_ALIGNMENT_CENTER else 0.,0),span)


func faults() -> Array:
	var list := []
	var words := {"notice":ink("notice"),"line":ink("status")}
	for id in words:
		if not words[id].has_area():
			continue
		for pad in game.front.thumbs.pads:
			if pad.at.distance_to(pad.at.clamp(words[id].position,words[id].end))<pad.r:
				list.append("%s under %s" % [id,pad.text])
	if words.notice.has_area() and words.line.has_area() and words.notice.intersects(words.line):
		list.append("notice through line")
	return list


func at_size(glass: Vector2i) -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = glass
	await wait(6)
	for state in ["raid","raid, notice up","target in the sights","notice up, no raid"]:
		game.notify(NEWS if "notice" in state else "")
		if not "notice" in state:
			game.ttl = 0
		game.yard.defense.active = state.begins_with("raid")
		var raider: Node3D = null
		if state.begins_with("target"):
			raider = game.spawn_enemy("raider",game.player.position-game.player.global_basis.z*8)
			raider.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
			raider.process_mode = Node.PROCESS_MODE_DISABLED
		await wait(12)
		if raider:
			# Down the sights, the target reads from the top of the screen.
			var eye: Camera3D = game.player.camera
			raider.global_position = eye.global_position-eye.global_basis.z*6-Vector3.UP*1.1
			await wait(2)
			game.armory.view.aim = 1
		game.hud.update_info(game)
		var bad := faults()
		var line := ink("status")
		if state!="notice up, no raid" and not line.has_area():
			bad.append("no line to measure")
		if "notice" in state and not ink("notice").has_area():
			bad.append("no notice to measure")
		check(bad.is_empty(),"%dx%d %s %s%s" % [glass.x,glass.y,state,bad," line at %s" % line if line.has_area() else ""])
		if raider:
			game.targets.erase(raider)
			raider.queue_free()
	game.yard.defense.active = false


func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	await wait(30)
	check(game.front!=null and game.front.thumbs!=null,"touch play")
	game.front.show_state("")
	paused = false
	game.story.mark("raid_prologue")
	game.yard.defense.process_mode = Node.PROCESS_MODE_DISABLED
	game.hp = 60
	game.bag.stock.food = 3
	for glass in GLASS:
		await at_size(glass)
	print("TOP LINE %d passed, %d failed" % [passed,failed])
	quit(int(failed>0))
