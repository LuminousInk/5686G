extends RefCounted

# Keep the established destination slot and its migration chain intact.
const SLOT := "user://act_one.v1.json"


static func saved() -> bool:
	return FileAccess.file_exists(SLOT)


static func enter(game, restart: bool) -> String:
	var old: String = game.saves.slot
	game.saves.slot = SLOT
	game.director.campaign = true
	if saved() and not restart:
		if game.saves.load_game():
			return "continued"
		game.saves.slot = old
		game.director.campaign = false
		return "Save unreadable. Shift + C starts over and keeps a backup."
	if restart and saved():
		# Do not overwrite a previous run until it has an independent recovery copy.
		var archive := "user://act_one.%d.json" % int(Time.get_unix_time_from_system())
		if FileAccess.file_exists(archive) or DirAccess.copy_absolute(ProjectSettings.globalize_path(SLOT),ProjectSettings.globalize_path(archive))!=OK:
			game.saves.slot = old
			game.director.campaign = false
			return "Could not back up Act One. Your save is unchanged."
	# The practice target belongs to free exploration.
	if is_instance_valid(game.dummy):
		game.targets.erase(game.dummy)
		game.dummy.collision_layer = 0
		game.dummy.hide()
	return "started"


static func travel_blocked(game) -> bool:
	return game.director.campaign and (game.story.at("act1_timetable","wake") or game.director.ending)


static func page_input(news: News, event: InputEvent, key: int) -> void:
	if key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_E] or event is InputEventScreenTouch or event is InputEventJoypadButton:
		news.take(event)
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		news.take(event)
