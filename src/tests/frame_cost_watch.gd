extends "res://tests/first_watch_hud_entry.gd"


func track_supplies(_game) -> bool:
	for i in 120:
		await process_frame
	preload("res://tests/frame_cost.gd").measure(root,"watch")
	return true
