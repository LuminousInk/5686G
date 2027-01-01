extends SceneTree
# Plays First Watch by touch alone, the way the phone build is held, and looks
# at every screen. Real screen contacts in window pixels; never sets a flag,
# item, position or camera. PHONE_OUT names an empty folder for stills.
const Posts = preload("res://first_watch/story/posts.gd")
const Walk = preload("res://gameplay/thumbs_portrait_layout.gd")
var host
var game
var watch
var t: Thumbs
var out := OS.get_environment("PHONE_OUT")
var rendered := DisplayServer.get_name()!="headless"
var shots := 0
var start := Time.get_ticks_msec()
var problems := []
var density := 1.0
var small := {}
var seen := {}


func _initialize() -> void:
	run.call_deferred()


func say(text: String) -> void:
	var where := ""
	if is_instance_valid(game):
		where = "  pos=%v hp=%d" % [game.player.global_position,game.hp]
	print("PHONE %7.1f  %s%s" % [(Time.get_ticks_msec()-start)/1000.,text,where])


func problem(text: String) -> void:
	problems.append(text)
	say("PROBLEM "+text)


func frames(n := 3) -> void:
	for i in n:
		await process_frame


func contact(finger: int, at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = finger
	e.position = root.get_screen_transform()*at
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func slide(finger: int, at: Vector2, by: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = finger
	e.position = root.get_screen_transform()*at
	e.relative = root.get_screen_transform().basis_xform(by)
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func tap(at: Vector2, finger := 0) -> void:
	contact(finger,at,true)
	await frames(2)
	contact(finger,at,false)
	await frames(3)


# Tap what a panel drew, and remember anything smaller than a thumb.
func press(view, id: String) -> bool:
	await frames(2)
	if not view.visible or not view.targets.has(id):
		problem("no '%s' control on %s; it offers %s" % [id,view.get_script().resource_path.get_file(),view.targets.keys()])
		return false
	measure(view)
	await tap(view.get_global_transform_with_canvas()*view.targets[id].get_center())
	return true


func measure(view) -> void:
	var to_screen: Transform2D = root.get_screen_transform()*view.get_global_transform_with_canvas()
	for id in view.targets:
		var glass: Vector2 = (to_screen*view.targets[id]).size/density
		var key: String = view.get_script().resource_path.get_file()+":"+id
		if minf(glass.x,glass.y)<40. and not small.has(key):
			small[key] = "%dx%d" % [glass.x,glass.y]
		if not Rect2(Vector2.ZERO,view.size).grow(6).encloses(view.targets[id]) and not seen.has("off "+key):
			seen["off "+key] = true
			problem("%s runs off the panel: %s in %s" % [key,view.targets[id],view.size])


# What the walking player can read and press: words off screen or under a button.
func hud(id: String) -> void:
	if not is_instance_valid(t):
		return
	var whole := root.get_visible_rect()
	say("%s mode=%s pads=%s action='%s' guide=%s" % [id,t.mode,t.pads.map(func(p): return p.text),watch.overlay.action,watch.overlay.layout.cards.keys()])
	var discs := []
	for p in t.pads:
		var at := t.get_global_transform_with_canvas()*(p.at as Vector2)
		discs.append([p.text,at,p.r])
		if not whole.grow(2).has_point(at+Vector2(p.r,p.r)) or not whole.grow(2).has_point(at-Vector2(p.r,p.r)):
			note_once("pad %s runs off the screen" % p.text)
	for i in discs.size():
		for j in i:
			if discs[i][1].distance_to(discs[j][1])<(discs[i][2]+discs[j][2])*.98:
				note_once("pads %s and %s overlap in %s" % [discs[i][0],discs[j][0],t.mode])
	if not game.hud.visible:
		return
	for key in game.hud.labels:
		var label: Label = game.hud.labels[key]
		if not label.is_visible_in_tree() or label.text.is_empty():
			continue
		var r := label.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,label.size)
		say("  label %s %dpx '%s' %s" % [key,label.get_theme_font_size("font_size"),label.text.replace("\n"," | "),r])
		if not whole.grow(2).encloses(r):
			note_once("HUD %s runs off the screen: '%s'" % [key,label.text])
		for d in discs:
			if r.grow(-4).grow_individual(d[2],d[2],d[2],d[2]).has_point(d[1]) and r.size.x<whole.size.x*.9:
				note_once("HUD %s sits under %s in %s: '%s'" % [key,d[0],t.mode,label.text])


func note_once(text: String) -> void:
	if not seen.has(text):
		seen[text] = true
		problem(text)


func shot(id: String) -> void:
	say("screen "+id)
	hud(id)
	if not rendered:
		return
	root.disable_3d = false
	RenderingServer.render_loop_enabled = true
	await frames(5)
	await RenderingServer.frame_post_draw
	shots += 1
	var image := root.get_texture().get_image()
	# Shown at the size the glass really is, so small type looks small.
	image.save_png("%s/%02d_%s.png" % [out,shots,id.validate_filename()])
	if is_instance_valid(watch):
		RenderingServer.render_loop_enabled = false
		root.disable_3d = true


func until(condition: Callable, seconds: float, what: String) -> bool:
	var limit := Time.get_ticks_msec()+int(seconds*1000)
	while not condition.call():
		if Time.get_ticks_msec()>limit:
			problem("waited %ds for %s" % [seconds,what])
			return false
		await process_frame
	return true


func thumb(id: String) -> Vector2:
	for item in t.pads:
		if item.id==id:
			return t.get_global_transform_with_canvas()*item.at
	return Vector2.INF


func use(id: String) -> bool:
	await frames(2)
	var at := thumb(id)
	if not at.is_finite():
		problem("no %s pad; pads are %s in mode %s" % [id,t.pads.map(func(p): return p.text),t.mode])
		return false
	await tap(at,5)
	return true


# Left thumb walks, right thumb turns toward the marker on screen.
func walk(id: String, seconds := 60.0) -> bool:
	var prompt := Posts.action(id,game.convoy.active())
	var stick := t.get_global_transform_with_canvas()*Walk.stick_center(t.size)
	var eye := t.size*Vector2(.62,.3)
	var limit := Time.get_ticks_msec()+int(seconds*1000)
	var was: Vector3 = game.player.global_position
	var still := 0
	var side := 1.0
	var reached := false
	contact(2,stick,true)
	contact(3,eye,true)
	while Time.get_ticks_msec()<limit:
		if watch.overlay.action==prompt or game.focus()==prompt:
			reached = true
			break
		if not watch.overlay.position_3d.is_finite():
			break
		var goal: Vector3 = watch.overlay.position_3d
		if watch.overlay.turning:
			goal.y = game.player.camera.global_position.y
		var way: Vector3 = goal-game.player.camera.global_position
		var yaw: float = angle_difference(game.player.rotation.y,atan2(-way.x,-way.z))
		var pitch: float = atan2(way.y,Vector2(way.x,way.z).length())-game.player.camera.rotation.x
		var rate: float = 2.5/maxf(t.size.x,t.size.y)*game.front.feel*GameSettings.sensitivity
		var turn := Vector2(-yaw,-pitch).limit_length(.15)/rate
		slide(3,eye,turn)
		var push := Vector2.UP*Walk.stick_radius(t.size)*(1.0 if absf(yaw)<.5 else .0)
		if still>90:
			push = Vector2(side,.35).normalized()*Walk.stick_radius(t.size)
			if still>170:
				still = 0
				side = -side
		slide(2,stick+push,Vector2.ZERO)
		await physics_frame
		still = still+1 if was.distance_to(game.player.global_position)<.01 or still>90 else 0
		was = game.player.global_position
	contact(2,stick,false)
	contact(3,eye,false)
	await create_timer(.4).timeout
	if reached and watch.overlay.action!=prompt:
		# The thumb came off and something else is under the reticle now.
		note_once("prompt for %s changed to '%s' on letting go" % [id,watch.overlay.action])
		if seconds>10.:
			return await walk(id,seconds*.5)
		reached = false
	if not reached:
		problem("could not walk to %s; marker %v prompt '%s'" % [id,watch.overlay.position_3d,watch.overlay.action])
	return reached


func track(id: String) -> bool:
	if watch.overlay.pin==id and watch.overlay.position_3d.is_finite():
		return true
	if not await use("Tab"):
		return false
	var book = watch.logbook
	if not await until(func(): return book.visible,5,"the logbook"):
		return false
	var tab := 3 if id in Posts.FINDS else 2 if id in Posts.JOBS else 0
	await press(book,"tab:%d" % tab)
	await frames(3)
	for i in 8:
		if book.targets.has(id) or not book.targets.has("list_next"):
			break
		await press(book,"list_next")
	if not await press(book,id):
		return false
	await shot("logbook_"+id)
	await press(book,"commit")
	return await until(func(): return not watch.busy() and watch.overlay.pin==id,5,"tracking "+id)


func run() -> void:
	var px := OS.get_environment("PHONE_SIZE").split("x")
	root.size = Vector2i(px[0].to_int(),px[1].to_int())
	density = OS.get_environment("PHONE_DPI").to_float()/160.
	if ResourceLoader.exists("res://gameplay/handset.gd"):
		load("res://gameplay/handset.gd").set("pretend_dpi",OS.get_environment("PHONE_DPI").to_int())
	if OS.get_environment("PHONE_TEXT"):
		load("res://first_watch/ui/preferences.gd").options.text = OS.get_environment("PHONE_TEXT").to_int()
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	host = current_scene
	await frames(10)
	await play()
	say("smaller than 40 units of glass: "+JSON.stringify(small))
	say("RESULT problems=%d shots=%d" % [problems.size(),shots])
	for text in problems:
		print("PHONE_PROBLEM ",text)
	RenderingServer.render_loop_enabled = true
	quit(0)


func play() -> void:
	var title = host.startup.title
	say("window %s canvas %s title %s compact=%s" % [root.size,root.get_visible_rect().size,title.size,title.compact_layout])
	await shot("title")
	await press(title,"settings")
	await shot("settings")
	await press(title.options,"back")
	await press(title,"travel")
	await shot("travel_desk")
	say("desk offers a way back: "+str(host.menu.has_method("can_leave") and host.menu.can_leave()))
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	Input.parse_input_event(esc)
	await frames(5)
	if not await press(title,"new"):
		return
	await shot("loading")
	if not await until(func(): return is_instance_valid(host.game) and is_instance_valid(host.game.watch) and not host.menu.loading,400,"New game"):
		return
	game = host.game
	watch = game.watch
	t = game.front.thumbs
	if rendered:
		RenderingServer.render_loop_enabled = false
		root.disable_3d = true
	await until(func(): return watch.opening.time>=4.,120,"the treatment")
	await shot("treatment")
	await until(func(): return watch.sub.cue=="Get up",180,"Get up")
	await shot("get_up")
	await press(watch.sub,"advance")
	await until(func(): return watch.overlay.visible and watch.overlay.position_3d.is_finite(),60,"Mara's marker")
	await shot("first_steps")
	if not await walk("ticket"):
		await shot("stuck_mara")
		return
	await shot("prompt_mara")
	await use("E")
	await until(func(): return watch.sub.visible and "survivors" in watch.sub.answers,120,"Mara's answers")
	await shot("mara_answers")
	await press(watch.sub,"survivors")
	await until(func(): return watch.sub.cue=="Power on",180,"Power on")
	await shot("power_on")
	await press(watch.sub,"advance")
	await until(func(): return watch.sub.cue=="Register",60,"Register")
	await press(watch.sub,"advance")
	for page in 5:
		await until(func(): return watch.creator.visible and watch.creator.page==page,8,"register page %d" % page)
		await shot("register_%d" % page)
		if page==0 and watch.creator.targets.has("name"):
			await press(watch.creator,"name")
			await shot("name_keys")
			for view in root.find_children("*","Control",true,false):
				if view.is_visible_in_tree() and view.get_script() and view.get_script().resource_path.ends_with("nameplate.gd"):
					await press(view,"back")
		await press(watch.creator,"next")
	if not game.convoy.active():
		problem("manifest not signed")
		return
	await until(func(): return watch.overlay.visible and not watch.busy(),180,"the debrief to end")
	await shot("briefing")
	for id in ["breaker","randy","tires","barrel","truck","defense","vance","fire"]:
		if not await track(id) or not await walk(id):
			await shot("stuck_"+id)
			continue
		await shot("prompt_"+id)
		await use("E")
		if id in Posts.JOBS or id=="fire":
			await until(func(): return watch.note.visible,5,id+" page")
		await frames(4)
		if id in Posts.JOBS:
			await shot("job_"+id)
			if watch.note.visible:
				if "fix" in watch.note.actions:
					await press(watch.note,"fix")
				else:
					say("cannot fix %s yet: %s" % [id,watch.note.actions])
					await press(watch.note,"back")
		elif id=="vance":
			await until(func(): return watch.sub.visible and "plan" in watch.sub.answers,90,"Vance's lead")
			await shot("lead")
			await press(watch.sub,"plan")
			await frames(10)
			if watch.sub.visible:
				await press(watch.sub,"back" if watch.sub.targets.has("back") else "advance")
	say("state route=%s found=%s fixed=%s stock=%s" % [game.convoy.route,game.convoy.found,game.convoy.fixed,game.bag.stock])
	if watch.note.visible:
		await shot("fire_page")
		await press(watch.note,"sleep")
		await shot("sleep_page")
		await press(watch.note,"dawn")
		await until(func(): return game.convoy.day==2 and not watch.busy(),60,"dawn")
	await shot("day_two")
	await menus()


func menus() -> void:
	if await use("Escape"):
		await shot("pause")
		await press(watch.pause,"save")
		await shot("pause_saved")
		await press(watch.pause,"resume")
	for id in ["I","Tab","B"]:
		await frames(5)
		if not await use(id):
			continue
		await frames(10)
		await shot("pad_"+id)
		say("mode "+t.mode+" screen "+str(game.hud.screen.current()))
		for i in 3:
			if t.mode=="walk":
				break
			if watch.logbook.visible:
				await press(watch.logbook,"back")
			elif watch.busy():
				break
			else:
				await use("Tab" if t.mode=="pad" else "B" if t.mode=="build" else "Escape")
		if t.mode!="walk":
			problem("could not leave "+id+" by touch; mode "+t.mode)
	var was := JSON.stringify(game.saves.snapshot().get("convoy",{}))
	if await use("Escape"):
		await press(watch.pause,"load")
		await press(watch.pause,"yes")
		await until(func(): return not watch.busy(),20,"the checkpoint to load")
		say("reload same convoy="+str(was==JSON.stringify(game.saves.snapshot().get("convoy",{}))))
	await shot("after_reload")
