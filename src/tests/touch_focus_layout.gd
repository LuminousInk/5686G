extends "res://tests/touch_play.gd"

# Real ordinary yard doors in a disposable save; no target identity fix is
# required by this test. Verify the cached layout only, across live aim changes.
const BASE := Vector3(-4,0,-27)
const DECK := .18
const BuildChecks = preload("res://tests/build_checks.gd")
var a: StaticBody3D
var b: StaticBody3D

func run() -> void:
	if FileAccess.file_exists(ConvoyState.SLOT) or FileAccess.file_exists("user://relief.v1.json") or FileAccess.file_exists("user://settings.cfg"):
		print("Use a fresh isolated profile")
		quit(2)
		return
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(480,320)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	beta = current_scene
	await ticks()
	if not check(beta.startup==null,"ordinary stock touch title") or not await Driver.retry_title(self):
		quit(2)
		return
	for i in 6000:
		if is_instance_valid(beta.game) and not beta.menu.loading:
			break
		await process_frame
	game = beta.game
	if not check(is_instance_valid(game) and game.front and game.front.thumbs and game.watch==null,"actual hosted ordinary mobile session"):
		quit(2)
		return
	t = game.front.thumbs
	for page in 4:
		await ticks(30)
		if not check(game.news.reading() and game.news.page==page,"ordinary opening page "+str(page)):
			quit(2)
			return
		tap(0,t.size*.5)
	await ticks(12)
	if not check(not paused and t.mode=="walk" and t.size==Vector2(480,320),"ordinary short landscape walk") or not await setup_doors():
		quit(2)
		return
	check(live_label("OPEN"),"actual A yard prompt maps to OPEN")
	tap(4,pad("E"))
	await ticks()
	check(a.get_meta("open",false) and not b.get_meta("open",false),"valid same-target touch opens only A")
	BuildChecks.look_at(game.player,BASE+Vector3(2,1.2,1))
	await ticks(4)
	t.lay()
	check(game.aim(3)==b and t.walk_focus=="Open door" and live_label("OPEN"),"fresh frame B uses current closed-door focus")
	tap(4,pad("E"))
	await ticks()
	check(a.get_meta("open",false) and b.get_meta("open",false),"valid next contact opens only the newly aimed B")
	# A genuine live no-yard target must immediately use ordinary focus or
	# remove E rather than retaining a previous yard prompt across frames.
	BuildChecks.look_at(game.player,game.player.camera.global_position+Vector3(0,8,-1))
	await ticks(4)
	t.lay()
	var ordinary: String = game.focus()
	check(game.yard.focus().is_empty() and t.walk_focus==ordinary,"fresh non-yard frame uses ordinary focus")
	var has_use := false
	for item in t.pads:
		if item.id=="E":
			has_use = true
	check(has_use==(not ordinary.is_empty()),"live E presence follows ordinary focus, no stale door")
	print("TOUCH_FOCUS_LAYOUT_RESULT passed=",passed," failed=",failed)
	quit(1 if failed else 0)

func live_label(label: String) -> bool:
	for item in t.pads:
		if item.id=="E":
			return item.text==label
	return false

func setup_doors() -> bool:
	# Restore-path construction is deliberate test setup only, not a claimed
	# normal campaign build or a substitute collider. Real production leaves.
	game.yard.clear()
	await ticks()
	for x in [0.,2.]:
		var floor_at := BASE+Vector3(x,0,0)
		var frame_at := BASE+Vector3(x,DECK,1)
		var leaf_at := BASE+Vector3(x-.525,DECK+.02,1)
		game.yard.construct("floor",floor_at,100)
		game.yard.construct("doorway",frame_at,100)
		game.yard.construct("gate_door",leaf_at,100)
	a = game.yard.placed.get(BASE+Vector3(-.525,DECK+.02,1))
	b = game.yard.placed.get(BASE+Vector3(1.475,DECK+.02,1))
	if not check(is_instance_valid(a) and is_instance_valid(b) and a!=b and a.get_rid()!=b.get_rid(),"two distinct actual gate door bodies"):
		return false
	game.player.position = BASE+Vector3(1,.003,3)
	BuildChecks.look_at(game.player,BASE+Vector3(0,1.2,1))
	await ticks(4)
	t.lay()
	return check(game.aim(3)==a and game.yard.focus()=="Open door" and t.walk_focus=="Open door" and not a.get_meta("open",false) and not b.get_meta("open",false),"actual first ray A and identical open-door label")
