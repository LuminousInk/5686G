extends "res://tests/terrain_verge_native.gd"

# Run the same script in different imported checkouts. Use fresh processes
# for the planner and for the player entry so one cannot warm the other.
func _initialize() -> void:
	seed(5686)
	super()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args==PackedStringArray(["entry"]):
		var start := Time.get_ticks_usec()
		if not await launch():
			quit(1)
			return
		print("ENTRY us=",Time.get_ticks_usec()-start," offsets=",world.relief.regional.size(),
			" sorted=",ordered(world.relief.regional))
		await current_scene.shutdown()
		return
	if not args.is_empty():
		printerr("Expected no arguments (preparation and tiles) or -- entry (New game)")
		quit(2)
		return
	var path := preload("res://content_path.gd").file("zones/i35_corridor.json")
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var stops: Array = JSON.parse_string(FileAccess.get_file_as_string("res://world/waystops.json"))
	var first = measure(plan,stops,"PREPARE")
	var profile = measure(plan,stops,"WARM")
	if first.regional!=profile.regional or first.foundations!=profile.foundations or \
			first.terrain_offsets!=profile.terrain_offsets or not profile.route_nodes.is_empty():
		printerr("Cold and warm preparation differ")
		quit(1)
		return
	first = null
	var t: int
	for pass_index in 2:
		for tile in [Vector2i(-1,0),Vector2i(-1,2),Vector2i(-1,-3),Vector2i(0,2)]:
			var grid := preload("res://world/travel_tiles.gd").Samples.new()
			t = Time.get_ticks_usec()
			grid.bake(profile,tile)
			print("TILE ",tile," us=",Time.get_ticks_usec()-t," vertices=",grid.heights.size()," done=",grid.complete)
			if not grid.complete or grid.heights.size()!=65536:
				quit(1)
				return
	quit()


func measure(plan: Dictionary, stops: Array, label: String):
	var profile = preload("res://world/relief.gd").new(plan)
	var before := OS.get_static_memory_usage()
	var t := Time.get_ticks_usec()
	profile.prepare_pads(stops)
	var elapsed := Time.get_ticks_usec()-t
	var current := OS.get_static_memory_usage()
	print(label," us=",elapsed," offsets=",profile.regional.size(),
		" foundations=",profile.foundations.size()," cuts=",profile.terrain_offsets.size()," static_delta=",current-before,
		" static=",current," peak=",OS.get_static_memory_peak_usage()," sorted=",ordered(profile.regional))
	return profile


func ordered(nodes: Dictionary) -> bool:
	var keys := nodes.keys()
	var sorted := keys.duplicate()
	sorted.sort()
	return keys==sorted
