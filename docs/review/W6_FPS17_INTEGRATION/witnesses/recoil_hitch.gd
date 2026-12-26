extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var zone := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(zone)
	for i in 15:
		await physics_frame
	var game = zone.get_node("Game")
	var view = game.armory.view
	var rows := []
	var all_ok := true
	for dt in [.0166666667,.05,.1,.2,.3,.5]:
		view.push = 0.0
		view.push_speed = 1.7
		view._process(dt)
		var projected: float = game.armory.zoom+view.push*22.0
		var ok: bool = is_finite(view.push) and is_finite(view.push_speed) and projected>=1.0 and projected<=179.0
		all_ok=all_ok and ok
		rows.append({"delta":dt,"push":view.push,"speed":view.push_speed,"projected_fov":projected,"ok":ok})
	print("RECOIL_HITCH ",JSON.stringify(rows))
	quit(0 if all_ok else 2)
