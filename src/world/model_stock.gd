extends RefCounted

# Load the owner's external collection on demand. The optional resource pack
# mounts under res://lone_kit and leaves the base game's resources authoritative.
const Downloads = preload("res://world/model_downloads.gd")
const Parts = preload("res://world/model_parts.gd")
const PACK := "LoneStarModels.pck"
const INDEX := "res://lone_kit/index.json"
const CHOICE := "user://local-model-folder.txt"
const HEIGHT := [19,20,21,22,23,24,25,26,27,28,29,30,31,33,34,35,36,37,50,53,
	55,56,57,59,63,66,72,73,74,77,78,79,80]
# Target lengths in metres. A mounted object only ever receives a uniform scale.
const SIZE := [
	1.13,.61,.34,1.23,1.26,.28,.55,1.03,1.12,1.18,
	1.03,1.02,.23,.98,1.12,.98,1.01,.28,.33,1.78,
	1.68,1.85,1.82,2.18,2.18,1.68,1.68,2.9,1.8,.75,
	1.7,1.8,.64,1.42,1.72,1.85,1.55,2.05,10.35,5.17,
	13.,4.91,9.45,13.,5.,2.51,4.82,2.62,22.,2.43,
	2.14,6.2,4.75,1.83,13.,48.,2.8,15.9,2.1,3.65,
	4.3,.45,1.,.32,.89,.75,.48,.39,.9,.65,
	.18,.85,.32,.31,.42,.28,.26,.81,1.02,.67,.77]
static var checked := false
static var records: Dictionary = {}
static var packed := false
static var source := ""


static func preference() -> String:
	if FileAccess.file_exists(CHOICE):
		return FileAccess.get_file_as_string(CHOICE).strip_edges()
	return ""


static func remember(folder: String,rows: Dictionary) -> bool:
	if packed or (not folder.is_empty() and rows.is_empty()):
		return false
	var file := FileAccess.open(CHOICE,FileAccess.WRITE)
	if not file:
		return false
	file.store_string(folder)
	file.flush()
	var ok := file.get_error()==OK
	file.close()
	if ok:
		source = folder
		records = rows
		checked = not rows.is_empty()
	return ok


static func ready() -> bool:
	if checked:
		return not records.is_empty()
	checked = true
	var directories: Array[String] = ["res://archive/private","user://"]
	if not OS.has_feature("editor"):
		directories.push_front(OS.get_executable_path().get_base_dir())
	elif OS.has_environment("LONESTAR_MODELS"):
		directories.push_front(OS.get_environment("LONESTAR_MODELS"))
	for directory in directories:
		var path := directory.path_join(PACK)
		if not FileAccess.file_exists(path):
			continue
		if ProjectSettings.load_resource_pack(ProjectSettings.globalize_path(path),false):
			break
	if FileAccess.file_exists(INDEX):
		var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
		if not value is Dictionary or value.get("version")!=1 or not value.get("models") is Dictionary:
			push_warning("Unsupported Lone Star model index")
			return false
		packed = true
		register_textures(value.get("textures",{}))
		for i: int in SIZE.size():
			var row: Dictionary = value.models.get(str(i),{})
			if not fit(i,row):
				continue
			row.path = "res://lone_kit/%02d/model.glb"%i
			if ResourceLoader.exists(row.path,"PackedScene"):
				records[i] = row
	else:
		var folders: Array[String] = []
		var choice := preference()
		if choice.is_absolute_path():
			folders.append(choice)
		for directory in directories:
			folders.append(directory.path_join("LoneStar-Sources"))
			folders.append(directory)
		for folder in folders:
			records = Downloads.discover(folder)
			if not records.is_empty():
				source = folder
				break
	if not records.is_empty():
		print("Lone Star • ",records.size()," local models indexed")
	return not records.is_empty()


static func register_textures(textures: Dictionary,folder := "res://lone_kit/") -> void:
	# The main game's UID table remains authoritative after a second pack mounts.
	for key: String in textures:
		var file: String = textures[key]
		if file!=file.simplify_path() or file.is_absolute_path() or file.begins_with(".."):
			continue
		var path := folder+file
		var id := ResourceUID.text_to_id(key)
		if id!=ResourceUID.INVALID_ID and not ResourceUID.has_id(id) and ResourceLoader.exists(path):
			ResourceUID.add_id(id,path)


static func fit(i: int,row: Dictionary) -> bool:
	var bounds: Array = Parts.primary(i,row.get("bounds",[]))
	if bounds.size()!=6:
		return false
	var low := Vector3(bounds[0],bounds[1],bounds[2])
	var span := Vector3(bounds[3],bounds[4],bounds[5])
	var length := span.y if i in HEIGHT else span[span.max_axis_index()]
	if length<.000001 or not span.is_finite() or not low.is_finite():
		return false
	row.pivot = low+Vector3(span.x,0.,span.z)*.5
	row.dimensions = span
	row.native_length = length
	# The full tail sweep would move the mast off its foot and the dog
	# off the centre of its paw prints. Use the fixed pivots instead.
	if i==57:
		row.pivot = Vector3(0.,low.y,0.)
	elif i==80:
		row.pivot = Vector3(0.,0.,.19)
		row.native_length = .78
	return true


static func acquire(slot: int) -> PackedScene:
	var row: Dictionary = records[slot]
	if not row.has("zip"):
		return ResourceLoader.load(row.path,"PackedScene") as PackedScene
	if row.has("pending"):
		var staged: PackedScene = row.pending
		row.erase("pending")
		return staged
	if row.has("cached"):
		var existing: PackedScene = row.cached.get_ref()
		if existing:
			return existing
	var loaded := Downloads.scene(slot,row)
	if not loaded or not fit(slot,row):
		records.erase(slot)
		return null
	row.cached = weakref(loaded)
	return loaded


static func available(slot: int) -> bool:
	return ready() and records.has(slot)


static func dimensions(slot: int, metres := 0.) -> Vector3:
	if not available(slot):
		return Vector3.ZERO
	var row: Dictionary = records[slot]
	if not row.has("dimensions"):
		var staged := acquire(slot)
		if not staged:
			return Vector3.ZERO
		row.pending = staged
	var ratio: float = (metres if metres>0. else SIZE[slot])/row.native_length
	return row.dimensions*ratio


static func place(parent: Node3D,slot: int,foot: Vector3,yaw := 0.,metres := 0.,
		distance := 155.,piece := "") -> Node3D:
	if not available(slot):
		return null
	var row: Dictionary = records[slot]
	var scene := acquire(slot)
	if not scene:
		return null
	var asset := scene.instantiate()
	if not asset is Node3D:
		asset.free()
		return null
	var partial := Parts.select(asset,slot,piece)
	if not partial.is_empty():
		row = row.duplicate()
		row.bounds = partial
		if not fit(slot,row):
			asset.free()
			return null
	var root := Node3D.new()
	root.name = "Archive%02d"%slot
	root.set_meta("model_slot",slot)
	# A live instance keeps the packed scene shared. Once its sector unloads,
	# an imported copy can be reclaimed along with the rest of the geometry.
	if row.has("zip"):
		root.set_meta("local_scene",scene)
	root.set_meta("model_label",row.name)
	root.set_meta("resolved_path",row.path)
	root.transform = Transform3D(Basis(Vector3.UP,yaw),foot)
	var pivot := Node3D.new()
	var factor: float = (metres if metres>0. else SIZE[slot])/row.native_length
	root.add_to_group(&"field_model")
	root.set_meta("model_bounds",row.dimensions*factor)
	root.set_meta("model_piece",piece)
	pivot.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*factor),-row.pivot*factor)
	pivot.add_child(asset)
	root.add_child(pivot)
	for obj: Node in pivot.find_children("*","Camera3D",true,false):
		obj.free()
	for obj: Node in pivot.find_children("*","Light3D",true,false):
		obj.free()
	for mesh: MeshInstance3D in pivot.find_children("*","MeshInstance3D",true,false):
		mesh.visibility_range_end = distance
		mesh.visibility_range_end_margin = minf(distance*.1,14.)
		if slot in [57,80]:
			mesh.extra_cull_margin = 12.
	preload("res://world/contact_patch.gd").add(root,slot,row.dimensions*factor)
	parent.add_child(root)
	if slot==57:
		cycle(root,"")
	return root


static func cycle(model: Node3D,clip: String,rate := 1.,fade := .22) -> AnimationPlayer:
	if not model:
		return null
	for player: AnimationPlayer in model.find_children("*","AnimationPlayer",true,false):
		for key: StringName in player.get_animation_list():
			if key==&"RESET" or (not clip.is_empty() and String(key)!=clip):
				continue
			player.get_animation(key).loop_mode = Animation.LOOP_LINEAR
			if not player.is_in_group(&"local_ambient"):
				player.add_to_group(&"local_ambient")
			player.play(key,fade,rate)
			player.advance(0.)
			return player
	return null


static func solid(model: Node3D,size: Vector3,offset := Vector3.ZERO) -> void:
	if not model:
		return
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = offset+Vector3.UP*size.y*.5
	body.add_child(shape)
	model.add_child(body)


static func park(parent: Node3D,slot: int,foot: Vector3,yaw: float,metres := 0.) -> Node3D:
	var dim := dimensions(slot,metres)
	if dim==Vector3.ZERO:
		return null
	var object := place(parent,slot,foot,yaw,metres,335.)
	if slot in [38,39,41,44,45,46,47]:
		solid(object,dim*Vector3(.88,.77,.91))
	elif slot==42:
		for offset: Vector2 in [Vector2(-.37,.135),Vector2(.018,-.117),Vector2(.335,.025)]:
			solid(object,dim*Vector3(.26,.84,.69),Vector3(offset.x*dim.x,0.,offset.y*dim.z))
	return object
