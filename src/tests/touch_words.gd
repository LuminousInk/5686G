extends SceneTree
# A tablet is a touch screen with room for the full panels, so it gets the desktop layout.
# LONESTAR_FIRST_WATCH=1 LONESTAR_FRONT=1 LONESTAR_TOUCH=1 godot --headless --path src --fixed-fps 60 -s res://tests/touch_words.gd
const KEYS := ["Arrow","Esc","Space  ","Q   ","E   ","Z   ","I   "]
var failed := 0
var passed := 0


# The real panels, drawing as usual, with every line of text written down.
class Enrollment extends "res://first_watch/ui/creator.gd":
	var said := []
	func ink(r: Rect2, words: String, font: Font, px: int, color: Color, align := 0, shade := false) -> void:
		said.append(words)
		super(r,words,font,px,color,align,shade)


class Settings extends "res://first_watch/ui/options.gd":
	var said := []
	func ink(r: Rect2, words: String, font: Font, px: int, color: Color, align := 0, shade := false) -> void:
		said.append(words)
		super(r,words,font,px,color,align,shade)


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> bool:
	passed += int(ok)
	failed += int(not ok)
	print("PASS " if ok else "FAIL ",label)
	return ok


# All gestures enter the actual viewport input path. No direct command/flag mutation.
func touch_at(index: int, at: Vector2, down: bool, canceled := false) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = at
	e.pressed = down
	e.canceled = canceled
	root.push_input(e,true)


func drag_at(index: int, previous: Vector2, at: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = at
	e.relative = at-previous
	root.push_input(e,true)


func tap(at: Vector2) -> void:
	touch_at(0,at,true)
	touch_at(0,at,false)


func cancel_gesture_controls(beta, title) -> bool:
	# Real title owns this loading screen; no underlying class/desk/options overlay.
	if not check(title.visible and not title.options.visible and not beta.class_picker.visible and not beta.menu.visible and title.loading==beta.menu and beta.startup.pending=="new" and beta.menu.loading and not beta.menu.cancelled and not beta.menu.returning,"only the genuine loading title owns input"):
		return false
	var r: Rect2 = title.targets["cancel_loading"]
	var transform: Transform2D = title.get_global_transform_with_canvas()
	var center: Vector2 = transform*r.get_center()
	var outside_local := Vector2(12,12)
	var outside: Vector2 = transform*outside_local
	var view := Rect2(Vector2.ZERO,Vector2(root.size))
	if not check(view.has_point(center) and view.has_point(outside) and title.hit(r.get_center())=="cancel_loading" and title.hit(outside_local).is_empty(),"transformed actual Cancel and empty outside hit"):
		return false
	for id in title.targets:
		if id!="cancel_loading" and not check(not r.intersects(title.targets[id]),"Cancel does not overlap "+str(id)):
			return false
	if not check((transform*(r.position+Vector2(0,r.size.y))-transform*r.position).length()>=44.0,"Cancel is at least 44 physical pixels tall"):
		return false
	# No awaited frames during the gestures: this is the same actual pending load.
	touch_at(0,center,true)
	if not check(title.pointer_owner==0 and title.pressed=="cancel_loading" and not beta.menu.cancelled,"first finger arms actual Cancel without activation"):
		return false
	touch_at(1,center,true)
	touch_at(1,center,false,true)
	if not check(title.pointer_owner==0 and title.pressed=="cancel_loading" and not beta.menu.cancelled,"canceled second finger neither activates nor steals first owner"):
		return false
	drag_at(0,center,outside)
	if not check(title.pointer_owner==0 and title.pressed.is_empty() and not beta.menu.cancelled,"drag out disarms but retains original owner"):
		return false
	drag_at(0,outside,center)
	touch_at(0,center,false)
	if not check(title.pointer_owner==-2 and title.pressed.is_empty() and not beta.menu.cancelled,"drag re-enter and release cannot re-arm or cancel"):
		return false
	touch_at(0,center,true)
	touch_at(0,center,false,true)
	if not check(title.pointer_owner==-2 and title.pressed.is_empty() and not beta.menu.cancelled,"canceled owning release does not activate"):
		return false
	tap(center)
	return check(beta.menu.cancelled,"ordinary fresh press and release activates actual Cancel")


func keys_in(said: Array) -> Array:
	return said.filter(func(line): return KEYS.any(func(key): return key in line))


func run() -> void:
	root.size = Vector2i(1280,800)
	if change_scene_to_file("res://beta/start.tscn")!=OK:
		quit(2)
		return
	await scene_changed
	var beta = current_scene
	for i in 4:
		await process_frame
	var title = beta.startup.title
	if not check(not FileAccess.file_exists(ConvoyState.SLOT),"fresh isolated save slot"):
		quit(2)
		return
	check(not title.compact_layout,"a 1280x800 tablet gets the full panels")
	# The loading page used to offer "Esc   Cancel" and nothing to tap.
	tap(title.get_global_transform_with_canvas()*title.targets["new"].get_center())
	for i in 600:
		if title.loading:
			break
		await process_frame
	for i in 3:
		title.queue_redraw()
		await process_frame
	if not check(title.loading!=null,"New game starts loading") or not check(title.targets.has("cancel_loading"),"the loading page has a Cancel to tap"):
		print("RESULT passed=%d failed=%d" % [passed,failed])
		quit(1)
		return
	if not cancel_gesture_controls(beta,title):
		print("RESULT passed=%d failed=%d" % [passed,failed])
		quit(1)
		return
	for i in 20000:
		if title.loading==null and not beta.menu.loading:
			break
		await process_frame
	check(title.visible and title.loading==null and not beta.menu.loading and not beta.menu.returning and not beta.menu.running and beta.startup.pending.is_empty(),"Cancel returns to selectable title, no pending load")
	check(not is_instance_valid(beta.game) or beta.game.watch==null,"Cancel never starts First Watch")
	check(not FileAccess.file_exists(ConvoyState.SLOT),"Cancel never creates a checkpoint")
	var form := Enrollment.new()
	root.add_child(form)
	form.open({},JSON.parse_string(FileAccess.get_file_as_string(preload("res://content_path.gd").file("items/weapons.json"))).weapons)
	for page in 5:
		form.page = page
		form.said.clear()
		form.queue_redraw()
		await process_frame
		await process_frame
		check(form.said.size()>6 and keys_in(form.said).is_empty(),"registration page %d names no keys %s" % [page+1,keys_in(form.said)])
	form.using_pad = true
	form.page = 0
	form.said.clear()
	form.queue_redraw()
	await process_frame
	await process_frame
	check(form.said.any(func(line): return "D-pad" in line),"a controller still gets its own words")
	form.queue_free()
	var host = preload("res://first_watch/ui/title.gd").new()
	root.add_child(host)
	var settings := Settings.new()
	host.add_child(settings)
	settings.size = Vector2(1280,720)
	settings.open()
	for page in 3:
		settings.page = page
		settings.said.clear()
		settings.queue_redraw()
		await process_frame
		await process_frame
		check(settings.said.size()>6 and keys_in(settings.said).is_empty(),"settings page %d names no keys %s" % [page+1,keys_in(settings.said)])
	host.queue_free()
	print("RESULT passed=%d failed=%d" % [passed,failed])
	await process_frame
	if failed>0:
		quit(1)
		return
	beta.auto_quit = true
	await beta.shutdown()
	quit(0)
