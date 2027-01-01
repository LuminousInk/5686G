extends "res://tests/touch_play.gd"

# Baseline-only isolated proof of target identity for ordinary mobile USE.
# Real production Settlement door leaves are built in a disposable fixture;
# only actual root InputEventScreenTouch/Drag dispatch performs the actions.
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
	if not check(not paused and t.mode=="walk" and t.size==Vector2(480,320),"ordinary short landscape walk"):
		quit(2)
		return
	if not await setup_doors():
		quit(2)
		return
	tap(4,pad("E"))
	await ticks()
	if not check(a.get_meta("open",false) and not b.get_meta("open",false),"valid same-target touch opens only A"):
		quit(2)
		return
	if not await setup_doors() or not await hold_turn(true):
		quit(2)
		return
	if not check(not a.get_meta("open",false) and not b.get_meta("open",false),"canceled touch crossing same label leaves both doors closed"):
		quit(2)
		return
	if not await setup_doors() or not await hold_turn(false):
		quit(2)
		return
	var a_open:bool=a.get_meta("open",false)
	var b_open:bool=b.get_meta("open",false)
	var reproduced:bool=not a_open and b_open
	print("TOUCH_TARGET_BASELINE_RESULT a_open=",a_open," b_open=",b_open," reproduced=",reproduced)
	check(not a_open and not b_open,"deferred USE cannot commit a different same-label door")
	if not await setup_doors():
		quit(2)
		return
	BuildChecks.look_at(game.player,BASE+Vector3(2,1.2,1))
	await ticks()
	if not check(game.aim(3)==b and game.yard.focus()=="Open door","actual keyboard target B"):
		quit(2)
		return
	key(KEY_E)
	await ticks()
	if not check(not a.get_meta("open",false) and b.get_meta("open",false),"ordinary keyboard E still opens its current B"):
		quit(2)
		return
	print("TOUCH_TARGET_BASELINE_CHECKS passed=",passed," failed=",failed)
	quit(1 if failed else 0)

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

func hold_turn(canceled:bool) -> bool:
	var use_at:Vector2=pad("E")
	var gaze_at:=Vector2(t.size.x*.46,t.size.y*.31)
	var turn_to: Vector3 = BASE+Vector3(2,1.2,1)-game.player.camera.global_position
	var target_yaw:=atan2(-turn_to.x,-turn_to.z)
	var rate:float=2.5/maxf(t.size.x,t.size.y)*t.front.feel
	var dx:float=-angle_difference(game.player.rotation.y,target_yaw)/rate
	if not check(use_at.is_finite() and (gaze_at+Vector2(dx,0)).x<t.size.x,"actual gaze path inside screen"):
		return false
	touch(4,use_at,true)
	touch(7,gaze_at,true)
	if not check(t.held.get(4)=="E" and t.gaze==7,"USE and independent gaze contacts owned"):
		return false
	drag(7,gaze_at,Vector2(dx,0))
	await ticks()
	t.lay()
	if not check(game.aim(3)==b and game.yard.focus()=="Open door" and t.walk_focus=="Open door","genuine gaze turns to distinct B with identical visible label"):
		return false
	if not check(pad("E").is_equal_approx(use_at) and not a.get_meta("open",false) and not b.get_meta("open",false),"same live USE pad, no action before release"):
		return false
	touch(4,use_at,false,canceled)
	touch(7,gaze_at+Vector2(dx,0),false)
	await ticks()
	return true
