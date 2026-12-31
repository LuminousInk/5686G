extends "res://tests/first_watch_inez.gd"

# Use the parent fixture's command with LONESTAR_TOUCH=1 and this script.
# Story replies and the campfire use screen touches. Walking, registration,
# starting a conversation and saving still use the parent keyboard inputs.
func run() -> void:
	if OS.get_environment("LONESTAR_TOUCH").is_empty():
		print("INEZ REFUSED: enable LONESTAR_TOUCH for this test")
		quit(2)
		return
	root.size = Vector2i(844,390) if path=="gate" else Vector2i(390,844)
	await process_frame
	print("INEZ TOUCH WINDOW ",root.size)
	await super.run()


func tap(code: int) -> void:
	if not is_instance_valid(w) or code<KEY_1 or code>KEY_9:
		await super.tap(code)
		return
	for i in 3:
		await process_frame
	var index := code-KEY_1
	var panel = w.note if w.note.visible else w.sub
	var target := Rect2()
	if panel.visible:
		var choices: Dictionary = w.note.actions if w.note.visible else w.sub.answers
		if index<choices.size():
			var id: String = choices.keys()[index]
			if panel.targets.has(id):
				target = panel.get_global_transform_with_canvas()*panel.targets[id]
	else:
		var screen: PadScreen = game.hud.screen
		# Wait for the previous speaker to fade and the new rows to be drawn.
		for i in 30:
			if screen.hush<=0. and screen.parting<=0. and not screen.spots.is_empty():
				break
			await process_frame
		var advance := Talk.options(game).is_empty()
		for spot in screen.spots:
			if advance or spot.row==index:
				target = screen.get_global_transform_with_canvas()*spot.rect
				break
	if not target.has_area() or not root.get_visible_rect().grow(.1).encloses(target):
		print("INEZ TOUCH FAIL row ",index," at ",target," in ",root.get_visible_rect())
		quit(1)
		return
	for down in [true,false]:
		var event := InputEventScreenTouch.new()
		event.index = 7
		event.position = target.get_center()
		event.pressed = down
		root.push_input(event,true)
		await process_frame
