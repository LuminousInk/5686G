extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func loaded(stream, id: String) -> bool:
	stream.request(stream.location(id,[0,0,0]))
	for i in 240:
		await process_frame
		if stream.loaded.has(id) and not stream.building.has(id):
			return true
	return false
func part(stream, id: String, key: String) -> Node3D:
	if not stream.loaded.has(id):
		return null
	for n in stream.loaded[id].get_children():
		if n.get_meta("instance_id","")==key:
			return n
	return null
func run() -> void:
	var zone := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(zone)
	for i in 15:
		await physics_frame
	var game = zone.get_node("Game")
	game.corridor.set_physics_process(false)
	var stream = game.corridor.sectors
	var saved: Dictionary = game.saves.snapshot()
	var good := JSON.stringify(saved)
	var initial: bool = game.saves.restore(good)
	var pre_loaded: bool = await loaded(stream,"belton")
	var pre_dam: bool = part(stream,"belton","belton_concrete_dam_00")!=null
	var invalid: Dictionary = saved.duplicate(true)
	invalid.runtime.progress.salvaged=["belton_concrete_dam_00"]
	var invalid_restore: bool = game.saves.restore(JSON.stringify(invalid))
	var post_loaded: bool = await loaded(stream,"belton")
	var post_dam: bool = part(stream,"belton","belton_concrete_dam_00")!=null
	var invalid_live: bool = "belton_concrete_dam_00" in game.progress.salvaged
	var good_again: bool = game.saves.restore(good)
	var legal_loaded: bool = await loaded(stream,"belton")
	var water := part(stream,"belton","belton_water_07")
	var before: int = game.bag.count("water")
	var grant: bool = water!=null and stream.salvage(water)
	var delta: int = game.bag.count("water")-before
	var duplicate_denied: bool = water!=null and not stream.salvage(water)
	var legal_doc: Dictionary = game.saves.snapshot()
	var legal_restore: bool = game.saves.restore(JSON.stringify(legal_doc))
	var reload: bool = await loaded(stream,"belton")
	var water_absent: bool = part(stream,"belton","belton_water_07")==null
	var dam_present: bool = part(stream,"belton","belton_concrete_dam_00")!=null
	var legacy: Dictionary = saved.duplicate(true)
	legacy.runtime.progress.erase("salvaged")
	var legacy_restore: bool = game.saves.restore(JSON.stringify(legacy))
	var legacy_empty: bool = game.progress.salvaged.is_empty()
	print("SALVAGE_SAVE_WITNESS ",JSON.stringify({"initial":initial,"pre_loaded":pre_loaded,"pre_dam":pre_dam,"invalid_restore":invalid_restore,"post_loaded":post_loaded,"post_dam":post_dam,"invalid_live":invalid_live,"good_again":good_again,"legal_loaded":legal_loaded,"grant":grant,"delta":delta,"duplicate_denied":duplicate_denied,"legal_restore":legal_restore,"reloaded":reload,"water_absent":water_absent,"dam_present":dam_present,"legacy_restore":legacy_restore,"legacy_empty":legacy_empty}))
	quit(0 if initial and pre_loaded and pre_dam and post_loaded and good_again and legal_loaded and grant and delta==1 and duplicate_denied and legal_restore and reload and water_absent and dam_present and legacy_restore and legacy_empty else 2)
