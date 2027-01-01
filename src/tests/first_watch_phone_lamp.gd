extends "res://tests/first_watch_hud_entry.gd"

# A phone has no F key, so the pause page carries the headlamp. Run the same
# isolated campaign as first_watch_hud_entry.gd, with and without LONESTAR_TOUCH=1.
var session
var thumbs: Thumbs


func tap(at: Vector2) -> void:
	touch(at,true)
	await process_frame
	touch(at,false)
	for frame in 3:
		await process_frame


func menu() -> bool:
	for pad in thumbs.pads:
		if pad.id=="Escape":
			await tap(pad.at)
			return session.watch.pause.visible
	return false


func pick(id: String) -> void:
	var page = session.watch.pause
	await tap(page.get_global_transform_with_canvas()*page.targets[id].get_center())


# Every choice on the page is whole, apart from the others and fit for a thumb.
func reachable() -> bool:
	var page = session.watch.pause
	var rows: Array = page.targets.values()
	for i in rows.size():
		if rows[i].size.y<43.9 or not Rect2(Vector2.ZERO,page.size).encloses(rows[i]):
			return false
		for j in i:
			if rows[i].intersects(rows[j]):
				return false
	return page.targets.size()==page.list.size()


func track_supplies(game) -> bool:
	session = game
	var lighting = game.get_parent().lighting
	if not phone:
		await key(KEY_ESCAPE)
		if not check(game.watch.pause.visible and not game.watch.pause.list.has("lamp"),"desktop pause is unchanged"):
			return false
		await key(KEY_ESCAPE)
		await key(KEY_F)
		return check(lighting.headlamp.visible,"desktop F still lights the headlamp")
	thumbs = game.front.thumbs
	for dimensions in [Vector2i(640,360),Vector2i(480,320),Vector2i(360,640),Vector2i(320,480)]:
		root.size = dimensions
		for frame in 4:
			await process_frame
		for lit in [true,false]:
			if not check(await menu() and game.watch.pause.list.get("lamp","")==("Headlamp on" if lit else "Headlamp off") and reachable(),
					"%s pause offers the headlamp, every choice in reach" % dimensions):
				return false
			await pick("lamp")
			if not check(lighting.headlamp.visible==lit and not paused and not game.watch.busy(),
					"headlamp is "+("on" if lit else "off")+" and play goes on"):
				return false
		# Day two adds the travel desk, the longest this page gets.
		game.convoy.day = 2
		var whole: bool = await menu() and game.watch.pause.list.size()==8 and reachable()
		game.convoy.day = 1
		if not check(whole,"%s holds all eight day two choices" % dimensions):
			return false
		await pick("resume")
	return check(not paused and not game.watch.busy(),"Resume returns to the walk")
