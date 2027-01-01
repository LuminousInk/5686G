extends "res://tests/opening_playthrough.gd"
var done := {}


func turn() -> void:
	var at := ""
	if game.yard.defense.active and in_raid():
		at = "raid"
	elif game.story.quests["act1_timetable"].stage=="first_bell":
		at = "yard"
	if at and not done.has(at) and (at=="raid" or not busy()):
		done[at] = true
		for i in 120 if at=="yard" else 20:
			await process_frame
		preload("res://tests/frame_cost.gd").measure(root,at)
		if at=="raid":
			quit()
			return
	await super()


func in_raid() -> bool:
	return game.story.quests["act1_timetable"].stage=="first_bell" and game.director.opening.in_sight()
