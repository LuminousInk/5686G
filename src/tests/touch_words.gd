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


func tap(at: Vector2) -> void:
	for down in [true,false]:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.position = at
		e.pressed = down
		root.push_input(e,true)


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
	check(title.loading!=null,"New game starts loading")
	if check(title.targets.has("cancel_loading"),"the loading page has a Cancel to tap"):
		check(title.targets["cancel_loading"].size.y>=44,"and it is thumb sized")
		tap(title.get_global_transform_with_canvas()*title.targets["cancel_loading"].get_center())
		for i in 20000:
			if title.loading==null and not beta.menu.loading:
				break
			await process_frame
		check(title.visible and title.loading==null and beta.game==null or title.visible and not beta.menu.loading,"Cancel comes back to the title")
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
	beta.auto_quit = true
	await beta.shutdown()
	quit(int(failed>0))
