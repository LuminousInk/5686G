extends SceneTree

# Run this script unchanged on both checkouts with an empty scratch
# QA_DIR. The witness lives outside the source and renderer evidence.
const MINIMUM := Vector2i(-2504,-14192)
const MAXIMUM := Vector2i(2504,400)
const STEP := 8
const COUNT := 627*1825


func _initialize() -> void:
	var folder := OS.get_environment("QA_DIR")
	var modes := OS.get_cmdline_user_args()
	if folder.is_empty() or not DirAccess.dir_exists_absolute(folder) or modes.size()!=1 or modes[0] not in ["record","compare"]:
		printerr("Use QA_DIR and -- record on the base or -- compare on the revision")
		quit(2)
		return
	var record: bool = modes[0]=="record"
	var file := folder.path_join("regional_base.f32")
	if record==FileAccess.file_exists(file):
		printerr("Require a new baseline path for record, existing for compare")
		quit(2)
		return
	var path := preload("res://content_path.gd").file("zones/i35_corridor.json")
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var profile = preload("res://world/relief.gd").new(plan)
	var stops: Array = JSON.parse_string(FileAccess.get_file_as_string("res://world/waystops.json"))
	profile.prepare_pads(stops)
	preload("res://world/eden/approach.gd").grade_spur({"plan":plan,"relief":profile})
	var heights := PackedFloat32Array()
	heights.resize(COUNT)
	var k := 0
	for z in range(MINIMUM.y,MAXIMUM.y+1,STEP):
		for x in range(MINIMUM.x,MAXIMUM.x+1,STEP):
			heights[k] = profile.terrain_node(x,z)
			k += 1
	print("ATLAS vertices=",k," foundations=",profile.foundations.size()," apron=",profile.terrain_offsets.size())
	if record:
		var f := FileAccess.open(file,FileAccess.WRITE)
		if not f:
			quit(1)
			return
		f.store_buffer(heights.to_byte_array())
		f.close()
		quit(int(FileAccess.get_file_as_bytes(file)!=heights.to_byte_array()))
		return
	var before := FileAccess.get_file_as_bytes(file).to_float32_array()
	if before.size()!=COUNT:
		quit(1)
		return
	var nodes: Dictionary = profile.get("regional")
	var changed := 0
	var unexpected := 0
	var peak := 0.
	var cells := {}
	for i in COUNT:
		var d := heights[i]-before[i]
		var p := MINIMUM+Vector2i(i%627,i/627)*STEP
		# Exact equality at every untouched vertex. At edited nodes each
		# operand was independently rounded when written to FORMAT_RF.
		if not is_finite(d) or (d!=0 and not nodes.has(p)) or absf(d-nodes.get(p,0.))>.00002:
			unexpected += 1
		if d!=0:
			changed += 1
			peak = maxf(peak,d)
			for offset in [Vector2i.ZERO,Vector2i.LEFT,Vector2i.UP,-Vector2i.ONE]:
				cells[p+offset*STEP] = true
	print("ATLAS changed=",changed," unchanged=",COUNT-changed," affected cells=",cells.size()," peak=",peak," unexpected=",unexpected)
	quit(int(unexpected>0 or changed==0))
