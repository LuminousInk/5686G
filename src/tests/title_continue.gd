extends SceneTree
# Continue on the title page: straight back to the saved yard, no opening pages, the same next step.
# Needs LONESTAR_FRONT=1 and a user folder where opening_playthrough.gd has just left a save.

func _initialize() -> void:
	play.call_deferred()


func play() -> void:
	var file := FileAccess.open("user://relief.v1.json",FileAccess.READ)
	if not file:
		return done("no save to continue")
	var saved: Dictionary = JSON.parse_string(file.get_as_text())
	change_scene_to_file("res://beta/start.tscn")
	await scene_changed
	var beta = current_scene
	await process_frame
	var page = beta.menu.front_page
	if page.rows()[page.at][1]!="continue":
		return done("Continue is not the first row")
	for down in [true,false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ENTER
		key.pressed = down
		Input.parse_input_event(key)
		await process_frame
	for i in 20000:
		if is_instance_valid(beta.game) and beta.menu.running and not beta.menu.loading:
			break
		await process_frame
	for i in 30:
		await process_frame
	var game = beta.game
	if not is_instance_valid(game):
		return done("no yard")
	print("CONTINUE  ",game.message,"  |  ",game.story.active_guidance().get("objective",""))
	if game.news.reading():
		return done("the opening pages came back")
	if not game.director.acting:
		return done("the story is not running")
	if game.story.order.size()==0 or not saved.has("story"):
		return done("the story was not loaded")
	if JSON.stringify(game.story.snapshot())!=JSON.stringify(saved.story):
		return done("the story differs from the save")
	done("")


func done(why: String) -> void:
	print("TITLE CONTINUE ","HELD  "+why if why else "PASSED")
	quit(1 if why else 0)
