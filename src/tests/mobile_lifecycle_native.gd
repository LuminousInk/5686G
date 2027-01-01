extends "res://tests/first_watch_hud_entry.gd"

# Ordinary fresh signed First Watch with real touch stick; only documented
# application notifications are injected. Linux headless is not Android OS QA.
var passed := 0
var failed := 0

func verdict(ok: bool, label: String) -> void:
	print("LIFECYCLE ", "PASS " if ok else "FAIL ",label)
	if ok:
		passed += 1
	else:
		failed += 1

func hold(label: String) -> void:
	print("LIFECYCLE HOLD ",label)
	quit(2)

func ticks(count: int) -> void:
	for i in count:
		await physics_frame
	await process_frame

func round_trip() -> void:
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await ticks(8)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await ticks(8)

func begin_stick(t: Thumbs) -> Vector2:
	var center := Layout.stick_center(t.size)
	var pull := Vector2.DOWN*Layout.stick_radius(t.size)
	touch(center,true)
	var drag := InputEventScreenDrag.new()
	drag.relative = pull
	drag.position = center+pull
	root.push_input(drag,true)
	await ticks(24)
	return center+pull

func tap_pad(t: Thumbs, id: String) -> bool:
	await process_frame
	t.lay()
	for pad in t.pads:
		if pad.id==id:
			touch(pad.at,true)
			await process_frame
			touch(pad.at,false)
			await process_frame
			return true
	return false

func tap_panel(panel, id: String) -> bool:
	for i in 5:
		await process_frame
		if panel.visible and panel.targets.has(id):
			var target: Rect2 = panel.get_global_transform_with_canvas()*panel.targets[id]
			if not target.has_area() or not root.get_visible_rect().grow(.1).encloses(target):
				return false
			touch(target.get_center(),true)
			await process_frame
			touch(target.get_center(),false)
			await process_frame
			return true
	return false

func has_resume(watch) -> bool:
	return watch.pause.visible and watch.pause.list.has("resume") and watch.pause.targets.has("resume")

# The ordinary HUD also owns a pause-mode Resume pad. Read its actual
# drawn label, visible physical hit circle and action before tapping.
func resume_pad(t: Thumbs) -> Rect2:
	if not t.is_visible_in_tree() or t.current()!="pause":
		return Rect2()
	t.lay()
	for pad in t.pads:
		if pad.id!="Escape" or pad.text!="RESUME":
			continue
		var radius: float = pad.r
		var bounds: Rect2 = t.get_global_transform_with_canvas()*Rect2(pad.at-Vector2.ONE*radius,Vector2.ONE*radius*2.)
		var viewport := root.get_visible_rect()
		var pixels := bounds.size*Vector2(root.size)/viewport.size
		if viewport.encloses(bounds) and minf(pixels.x,pixels.y)>=44.:
			print("LIFECYCLE ACTUAL generic_resume label=",pad.text," bounds=",bounds," target_px=",pixels)
			return bounds
	print("LIFECYCLE ACTUAL generic_resume missing or too small")
	return Rect2()

func run() -> void:
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if not phone or scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/") or FileAccess.file_exists(ConvoyState.SLOT):
		hold("fresh isolated touch campaign required")
		return
	root.size = Vector2i(915,412)
	await process_frame
	if not check(root.size==Vector2i(915,412) and change_scene_to_file("res://beta/start.tscn")==OK,"915x412 landscape and actual beta entry"):
		return
	await scene_changed
	var beta = current_scene
	await process_frame
	if not check(is_instance_valid(beta.startup) and beta.startup.title.visible and beta.startup.title.cursor=="new","actual fresh title"):
		return
	await key(KEY_ENTER)
	for frame in 30000:
		if is_instance_valid(beta.game) and is_instance_valid(beta.game.watch) and not beta.menu.loading:
			break
		await process_frame
	var game = beta.game
	if not check(is_instance_valid(game) and is_instance_valid(game.watch) and is_instance_valid(game.front) and is_instance_valid(game.front.thumbs) and not beta.menu.loading,"actual touch First Watch loaded"):
		return
	var watch = game.watch
	var t: Thumbs = game.front.thumbs
	for cue in ["Skip treatment","Get up"]:
		if not check(watch.sub.visible and watch.sub.cue==cue,"actual treatment "+cue):
			return
		await key(KEY_ENTER)
	for frame in 180:
		await process_frame
		if watch.overlay.visible and t.mode=="walk":
			break
	if not await walk_to_mara(game) or not await register(watch):
		return
	await key(KEY_F5)
	await ticks(8)
	var prior := FileAccess.get_file_as_bytes(ConvoyState.SLOT)
	if not check(game.convoy.active() and not game.car.driving and not watch.busy() and not paused and t.current()=="walk" and not prior.is_empty(),"real signed on-foot checkpoint"):
		return
	var stock: Dictionary = game.bag.stock.duplicate(true)
	var story: Dictionary = game.story.snapshot()
	var profile: Dictionary = game.convoy.profile.duplicate(true)
	var day: int = game.convoy.day
	var route: String = game.convoy.route
	var tracked: String = game.convoy.tracked
	var origin: Vector3 = game.player.global_position
	# Reverse the actual clear approach just walked to Mara, no teleport.
	var last := await begin_stick(t)
	if t.stick<0 or t.axis.length()<.5 or game.player.global_position.distance_to(origin)<.1:
		hold("real pre-background touch movement not obtained")
		return
	verdict(true,"actual signed walk uses held touch")
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var stopped: Vector3 = game.player.global_position
	await ticks(12)
	verdict(paused and game.player.global_position.distance_to(stopped)<.001,"background stops physical movement")
	verdict(t.stick<0 and t.gaze<0 and t.axis==Vector2.ZERO and t.held.is_empty() and not t.fire and not t.aim,"background cancels old contact and aim")
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await ticks(12)
	var prompt := has_resume(watch)
	var mode: String = t.current()
	print("LIFECYCLE ACTUAL foreground paused=",paused," pause_visible=",watch.pause.visible," resume=",prompt," touch_mode=",mode)
	var generic := resume_pad(t)
	var foreground_ready := prompt
	if not paused and not watch.busy():
		# Only a fresh contact is allowed to move; old release cannot act.
		touch(last,false)
		await ticks(6)
		var start: Vector3 = game.player.global_position
		var fresh := await begin_stick(t)
		foreground_ready = game.player.global_position.distance_to(start)>.1
		touch(fresh,false)
		await ticks(6)
	else:
		touch(last,false)
		await ticks(6)
	# A generic visible Resume pad must actually resume or expose an ordinary
	# visible Watch Resume, never silently change state or require hidden input.
	if paused and not watch.pause.visible:
		if not generic.has_area():
			verdict(false,"foreground has visible usable Resume or working fresh touch")
			hold("no actual visible Resume")
			return
		if not await tap_pad(t,"Escape"):
			hold("normal Resume button unavailable")
			return
		await ticks(4)
		foreground_ready = not paused or has_resume(watch)
		print("LIFECYCLE ACTUAL generic_resume_response paused=",paused," watch_resume=",has_resume(watch))
	verdict(foreground_ready,"foreground has visible usable Resume or working fresh touch")
	if watch.pause.visible:
		if not await tap_panel(watch.pause,"resume"):
			hold("normal Resume target unavailable")
			return
	await ticks(6)
	verdict(not paused and not watch.busy() and t.current()=="walk","recovery via ordinary visible controls")
	var recover_start: Vector3 = game.player.global_position
	var recovered := await begin_stick(t)
	verdict(game.player.global_position.distance_to(recover_start)>.1,"fresh touch moves again after ordinary recovery")
	touch(recovered,false)
	await ticks(6)
	if not await tap_pad(t,"Escape"):
		hold("manual menu touch unavailable")
		return
	await ticks(4)
	if not check(paused and has_resume(watch),"manual pause opened normally"):
		return
	await round_trip()
	verdict(paused and has_resume(watch),"explicit manual pause preserved by background and foreground")
	if not await tap_panel(watch.pause,"resume"):
		hold("explicit Resume target unavailable")
		return
	await ticks(4)
	if not await tap_pad(t,"Tab"):
		hold("TX77 touch unavailable")
		return
	await ticks(4)
	if not check(paused and watch.logbook.visible,"actual TX77 modal owns pause"):
		return
	var tab: int = watch.logbook.tab
	await round_trip()
	verdict(paused and watch.logbook.visible and watch.logbook.tab==tab and not watch.pause.visible,"pre-existing TX77 modal and tab preserved")
	if not await tap_panel(watch.logbook,"back"):
		hold("TX77 back target unavailable")
		return
	await ticks(4)
	verdict(not paused and not watch.busy(),"ordinary modal exit restores controls")
	verdict(FileAccess.get_file_as_bytes(ConvoyState.SLOT)==prior and game.bag.stock==stock and game.story.snapshot()==story and game.convoy.profile==profile and game.convoy.day==day and game.convoy.route==route and game.convoy.tracked==tracked,"checkpoint bytes, signed identity, story, stock and route unchanged")
	print("LIFECYCLE RESULT passed=",passed," failed=",failed)
	quit(1 if failed else 0)
