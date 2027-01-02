extends SceneTree

# Check by default. Generate only from the live solver and only when
# every window still clears the stock routes and waystops.
const Regional = preload("res://world/regional_relief.gd")
const Table = preload("res://world/regional_table.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and args!=PackedStringArray(["write"]):
		printerr("Expected no arguments (verify) or -- write (regenerate)")
		quit(2)
		return
	var path := preload("res://content_path.gd").file("zones/i35_corridor.json")
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var stops: Array = JSON.parse_string(FileAccess.get_file_as_string("res://world/waystops.json"))
	var profile = preload("res://world/relief.gd").new(plan)
	var rows := []
	var offsets := Regional.bake(profile,stops,rows)
	if rows!=Regional.WINDOWS or offsets.is_empty() or offsets.size()>60000:
		printerr("Incomplete survey or invalid node count")
		quit(1)
		return
	var data := Table.encode(profile,rows,stops,offsets)
	if Table.decode(profile,rows,stops,data)!=offsets:
		printerr("Lossless regional round trip failed")
		quit(1)
		return
	if not args.is_empty():
		var file := FileAccess.open(Table.PATH,FileAccess.WRITE)
		if not file or not file.store_buffer(data):
			printerr("Could not write regional table")
			quit(1)
			return
		file.close()
	if Table.read()!=data:
		printerr("Missing or stale regional table")
		quit(1)
		return
	print("REGIONAL_TABLE_PASS windows=",rows.size()," nodes=",offsets.size()," bytes=",data.size())
	quit()
