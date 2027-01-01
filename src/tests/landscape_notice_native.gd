extends "res://tests/first_watch_inez_touch.gd"

# Native source-only observation: real signed route to dawn, actual BELL touch,
# native Font/Label bounds. The longer authored report is measured in a separate
# temporary Label using the real HUD layout and real touch pads; it does not
# claim a story event or mutate any gameplay state. No private assets/device.
const REPORT := "Randy reports: gate changes 6:40 / star mark."
var measured := 0
var intersections := 0
var fixture_errors := 0

func observe(ok: bool, words: String) -> bool:
	print("NOTICE_FIXTURE_", "PASS " if ok else "HOLD ", words)
	if not ok:
		fixture_errors += 1
	return ok

func settle(dimensions: Vector2i) -> bool:
	root.size = dimensions
	for i in 8:
		await process_frame
	var thumbs: Thumbs = game.front.thumbs
	return observe(root.size==dimensions and root.get_visible_rect().size==Vector2(dimensions)
		and thumbs.mode=="walk" and thumbs.pads.size()>0
		and game.hud.visible and game.hud.art.size.x>0. and game.hud.art.size.y>0.,
		"native walk HUD window="+str(root.size)+" viewport="+str(root.get_visible_rect().size)
		+" art="+str(game.hud.art.size)+" pads="+str(thumbs.size))

func bell_center() -> Vector2:
	for pad in game.front.thumbs.pads:
		if pad.id=="V" and pad.text=="BELL":
			return pad.at
	return Vector2.INF

func touch_edge(at: Vector2, down: bool, cancel := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index=17
	event.position=at
	event.pressed=down
	event.canceled=cancel
	root.push_input(event,true)
	await process_frame

func render_bounds(label: Label, description: String) -> bool:
	if not observe(label.is_visible_in_tree() and not label.text.is_empty() and label.has_method("get_character_bounds"),
		"visible native Label with character bounds: "+description):
		return false
	var thumbs: Thumbs = game.front.thumbs
	var label_transform := label.get_global_transform_with_canvas()
	var touch_transform := thumbs.get_global_transform_with_canvas()
	var outline: int = label.get_theme_constant("outline_size")
	var glyphs := 0
	var overlaps: Dictionary = {}
	var union := Rect2()
	for i in label.text.length():
		if label.text[i].strip_edges().is_empty():
			continue
		var local: Rect2 = label.call("get_character_bounds",i)
		if not local.has_area():
			continue
		var footprint: Rect2 = label_transform*local.grow(float(outline))
		union = footprint if glyphs==0 else union.merge(footprint)
		glyphs += 1
		for pad in thumbs.pads:
			var r: float = pad.r*1.18
			var target: Rect2 = touch_transform*Rect2(pad.at-Vector2.ONE*r,Vector2.ONE*r*2.)
			if footprint.intersects(target):
				overlaps[pad.id] = target
	if not observe(glyphs>0,"actual shaped non-whitespace characters="+str(glyphs)):
		return false
	var confined := root.get_visible_rect().encloses(union)
	var hit := not overlaps.is_empty()
	measured += 1
	if hit or not confined:
		intersections += 1
	print("NOTICE_GEOMETRY ",JSON.stringify({"description":description,"requested":str(root.size),
		"viewport":str(root.get_visible_rect().size),"characters":glyphs,"font":label.get_theme_font("font").get_font_name(),
		"points":label.get_theme_font_size("font_size"),"text":label.text,"glyph_outline_bounds":str(union),
		"label_bounds":str(label_transform*Rect2(Vector2.ZERO,label.size)),
		"confined":confined,"overlap_pads":overlaps.keys(),"overlap_rects":str(overlaps)}))
	return true

func report_geometry() -> bool:
	var source_label: Label = game.hud.labels.notice
	var label := source_label.duplicate() as Label
	var size := root.get_visible_rect().size
	var compact := size.x<=760.
	var unit := 1.0 if compact else clampf(size.y/720.,.8,3.)
	var edge := 14.0 if compact else roundf(52.*unit)
	var points := 15 if compact else roundi(19.*unit)
	var pos := Vector2(edge,(24. if compact else 40.)*unit)
	var wide := minf(420.*unit,size.x-edge*2.)
	var rect: Rect2 = game.hud.walk_notice_rect(game,size,REPORT,points)
	if rect.has_area():
		pos=rect.position
		wide=rect.size.x
	game.hud.art.add_child(label)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.visible=true
	label.text=REPORT
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	label.add_theme_font_size_override("font_size",points)
	label.position=pos.round()
	label.size=Vector2(wide,HudArt.font().get_multiline_string_size(REPORT,HORIZONTAL_ALIGNMENT_LEFT,wide,points).y)
	await process_frame
	await process_frame
	print("NOTICE_REFLOW ",size," has_area=",rect.has_area()," rect=",rect," original_preserved=",not rect.has_area())
	var ok := render_bounds(label,"detached authored Randy report / pending watch")
	label.free()
	return ok

func inquiry() -> bool:
	if not observe(game.convoy.active() and game.convoy.day==2 and not game.yard.defense.active
		and game.director.due()=="raid_prologue","ordinary Day 2 after signed route and voluntary dawn"):
		return false
	var stock: Dictionary = game.bag.stock.duplicate(true)
	var story: Dictionary = game.story.snapshot()
	for dimensions in [Vector2i(480,320),Vector2i(915,412)]:
		if not await settle(dimensions):
			return false
		if not await report_geometry():
			return false
		var at := bell_center()
		if not observe(at.is_finite(),"actual pending BELL touch pad"):
			return false
		await touch_edge(at,true)
		await touch_edge(at,false,true)
		if not observe(not game.yard.defense.active and game.director.due()=="raid_prologue",
			"canceled BELL leaves actual pending watch"):
			return false
		await touch_edge(at,true)
		var drag := InputEventScreenDrag.new()
		drag.index=17
		drag.position=Vector2.ZERO
		drag.relative=drag.position-at
		root.push_input(drag,true)
		await process_frame
		await touch_edge(drag.position,false)
		if not observe(not game.yard.defense.active and game.director.due()=="raid_prologue"
			and game.bag.stock==stock and game.story.snapshot()==story,"drag-off BELL leaves stock/story unchanged"):
			return false
	if not await settle(Vector2i(480,320)):
		return false
	var at := bell_center()
	if not observe(at.is_finite(),"actual BELL still offered"):
		return false
	await touch_edge(at,true)
	await touch_edge(at,false)
	for i in 12:
		await physics_frame
		if game.yard.defense.active and game.hud.labels.notice.is_visible_in_tree():
			break
	if not observe(game.yard.defense.active and game.director.fighting and game.director.label=="raid_prologue"
		and game.ttl>0,"accepted BELL starts one real prologue"):
		return false
	for dimensions in [Vector2i(480,320),Vector2i(915,412)]:
		if not await settle(dimensions):
			return false
		var label: Label = game.hud.labels.notice
		var expected: String = Thumbs.plain(game.director.words.raids.raid_prologue.title).replace("   ·   ","\n")
		if not observe(label.text==expected,"actual runtime warning text"):
			return false
		if not render_bounds(label,"actual active raid notice"):
			return false
	return observe(measured==4,"four native geometry samples (two detached report, two live warning)")

func run() -> void:
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if not observe(path=="gate" and not OS.get_environment("LONESTAR_TOUCH").is_empty()
		and not scratch.is_empty() and ProjectSettings.globalize_path("user://").begins_with(scratch+"/")
		and not FileAccess.file_exists(ConvoyState.SLOT),"fresh isolated gate path and touch"):
		quit(2)
		return
	root.size=Vector2i(844,390)
	await process_frame
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))!=OK:
		quit(2)
		return
	await scene_changed
	await process_frame
	var beta = current_scene
	if not observe(is_instance_valid(beta.startup) and beta.startup.title.visible
		and beta.startup.title.cursor=="new","normal New Game"):
		quit(2)
		return
	await tap(KEY_ENTER)
	for i in 30000:
		if is_instance_valid(beta.game) and is_instance_valid(beta.game.watch) and not beta.menu.loading:
			break
		await process_frame
	if not observe(is_instance_valid(beta.game) and is_instance_valid(beta.game.watch),"actual campaign loaded"):
		quit(2)
		return
	game=beta.game
	w=game.watch
	if not await handover() or not await night() or not await inquiry():
		print("NOTICE_GEOMETRY_HOLD measured=",measured," errors=",fixture_errors)
		quit(2)
		return
	print("NOTICE_GEOMETRY_RESULT samples=",measured," overlap_or_clip=",intersections," fixture_errors=",fixture_errors,
		"; no physical device/render claim")
	# Actual source result: fail for visible overlap, not for a hypothesis.
	if intersections>0:
		quit(1)
		return
	await beta.shutdown()
