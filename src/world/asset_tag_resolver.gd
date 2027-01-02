extends RefCounted

const Civic = preload("res://world/civic.gd")
const OriginalMission = preload("res://world/owner_mission/kit.gd")
const ContentPath = preload("res://content_path.gd")
# Frozen once after authoritative asset resolution; workers only read this.
var original_mission_ready := false

var slots: Dictionary
var references: Dictionary
var sequence := 0
var mounted: Dictionary[String, bool] = {}
var slot_paths: Dictionary[String, String] = {}
var reference_paths: Dictionary[String, String] = {}
var meshes := {}
var shapes := {}
var materials := {}
var inventory := {}


func _init(manifest: Dictionary) -> void:
	slots = manifest.slots
	references = manifest.references
	# Build once. Sector workers only read these tables. Exported PCKs can
	# contain an imported resource without the original .glb source file.
	for folder: String in ["res://archive","res://assets/archive"]:
		if DirAccess.dir_exists_absolute(folder):
			scan(folder)
	for key: String in slots:
		var path: String = slots[key].get("mesh_path","")
		if path.ends_with(".glb") and (mounted.has(path) or ("archive/" not in path and ResourceLoader.exists(path,"PackedScene"))):
			mounted[path] = true
			slot_paths[key] = path
	for code: String in references:
		var path := "res://assets/archive/"+code+".glb"
		if mounted.has(path):
			reference_paths[code] = path
	original_mission_ready = admit_original_mission()


func admit_original_mission() -> bool:
	if not OriginalMission.selected():
		return false
	var zone: Variant = JSON.parse_string(FileAccess.get_file_as_string(ContentPath.file("zones/mission.json")))
	if not zone is Dictionary or zone.get("id","")!="mission" or not zone.get("objects",[]) is Array:
		return false
	var seen := {}
	for entry: Variant in zone.objects:
		if not entry is Dictionary:
			return false
		var id: String = str(entry.get("instance_id",""))
		if not OriginalMission.ORIGINAL_SLOTS.has(id):
			continue
		var kind: String = OriginalMission.ORIGINAL_SLOTS[id]
		if seen.has(id) or id!="mission_"+str(entry.get("id","")) or entry.get("asset_tag","")!="landmark."+kind:
			return false
		if not entry.has("mesh_path") or not entry.has("archive_key") or not lookup(entry).is_empty():
			return false
		seen[id] = true
	if seen.size()!=OriginalMission.ORIGINAL_SLOTS.size():
		return false
	if not ResourceLoader.exists("res://interiors/infirmary.tscn","PackedScene"):
		return false
	for surface: String in ["concrete","brick","iron"]:
		for suffix: String in ["_color.png","_normal.png"]:
			if not ResourceLoader.exists("res://rendering/materials/"+surface+suffix,"Texture2D"):
				return false
	if not ResourceLoader.exists("res://rendering/materials/soil_color.png","Texture2D"):
		return false
	for layer: String in ["rock_face_03","sandstone_cracks","dry_riverbed_rock"]:
		for suffix: String in ["_height.webp","_normal.webp"]:
			if not ResourceLoader.exists("res://world/materials/"+layer+suffix,"Texture2D"):
				return false
	return true


func scan(folder: String) -> void:
	for file: String in ResourceLoader.list_directory(folder):
		var path := folder.path_join(file)
		if file.ends_with("/"):
			scan(path.trim_suffix("/"))
		elif path.ends_with(".glb") and ResourceLoader.exists(path,"PackedScene"):
			mounted[path] = true


func lookup(item: Dictionary) -> String:
	# Scarlet's raw source is not the separately fit, approved static visual.
	# Normal source builds retain the original labeled collider/fallback.
	if item.get("instance_id","")=="eden_scarlet_16":
		var prepared: String = item.mesh_path
		if OS.has_feature("owner_preview") and mounted.has(prepared) and FileAccess.file_exists(prepared) and FileAccess.get_sha256(prepared)=="ef01d6ee1a4b6e0e1f605fc130b6e5c7373f50b0a9496f21b1c6e3b3dc11e098":
			return prepared
		return ""
	if mounted.is_empty():
		return ""
	var direct: String = item.mesh_path
	if mounted.has(direct):
		return direct
	var code: String = item.get("ls_tag","")
	if reference_paths.has(code):
		return reference_paths[code]
	if slot_paths.has(item.archive_key):
		return slot_paths[item.archive_key]
	return slot_paths.get(item.asset_tag,"")


func tag(body: Node, item: Dictionary, path: String) -> void:
	for key: String in ["asset_tag","archive_key","mesh_path"]:
		body.set_meta(key,item[key])
	sequence += 1
	body.set_meta("instance_id",item.instance_id if item.has("instance_id") else str(item.id)+"_"+str(sequence))
	var code: String = item.get("ls_tag","")
	if references.has(code):
		body.set_meta("ls_tag",code)
		for key: String in ["provider_id","source_url","tier"]:
			body.set_meta(key,references[code][key])
	body.set_meta("placeholder_pending",path.is_empty())
	body.set_meta("resolved_path",path)
	body.set_meta("fallback_greybox",item.fallback_greybox)
	inventory[item.asset_tag] = path


func spec(key: String, size: Vector3, color: Color, label: String) -> Dictionary:
	var archive := key.replace(".","/")
	return {"id":key.replace(".","_"),"asset_tag":key,"archive_key":archive,
		"mesh_path":"res://archive/"+archive+".glb","collision":"static_box",
		"fallback_greybox":{"size":[size.x,size.y,size.z],"color":color.to_html(false),"label":label,"shape":"box"}}


func create(item: Dictionary, steps: Variant = null) -> Node3D:
	var data: Dictionary = item.fallback_greybox
	var size: Vector3 = Vector3(data.size[0],data.size[1],data.size[2])
	var body := StaticBody3D.new()
	body.name = item.id
	var visual := Node3D.new()
	visual.name = "VisualRoot"
	body.add_child(visual)
	if item.asset_tag.begins_with("npc."):
		visual.rotation.y = PI
	var path: String = item.resolved if item.has("resolved") else lookup(item)
	if path!="":
		var model := (item.prefetched if item.has("prefetched") else load(path)) as PackedScene
		if model:
			visual.add_child(model.instantiate())
		else:
			path = ""
	tag(body,item,path)
	var original_mission: bool = path.is_empty() and original_mission_ready and OriginalMission.original_slot(str(item.get("instance_id",item.id)),item.asset_tag.get_slice(".",1))
	if original_mission:
		body.set_meta("owner_original_mission_geometry",true)
	body.set_meta("label",data.label)
	if path=="" and item.id.begins_with("capitol_") and preload("res://world/south/congress.gd").seat(item,body,visual,steps):
		return body
	if path=="" and item.asset_tag in ["landmark.red_rocket","vehicle.comanche_buggy","landmark.chop_shop"]:
		preload("res://world/comanche.gd").new().dress(body,item.asset_tag)
	elif path=="" and Civic.supports(item.asset_tag.get_slice(".",1)):
		var kit: Civic = item.get("prepared_civic")
		var kind: String = item.asset_tag.get_slice(".",1)
		if not kit:
			kit = OriginalMission.new() if original_mission else Civic.new()
			kit.prepare(item.id,kind,size,data.label)
		kit.publish(visual,kind,size,steps)
		if item.asset_tag=="landmark.capitol_dome":
			size.y += 4.15
		if item.asset_tag=="landmark.mission_facade":
			size.y = 10.
		if item.asset_tag.ends_with("_shop"):
			var canopy := CollisionShape3D.new()
			var roof := BoxShape3D.new()
			roof.size = Vector3(31,.25,20)
			canopy.shape = roof
			canopy.position = Vector3(0,8,10)
			body.add_child(canopy)
	elif path=="":
		var mesh := MeshInstance3D.new()
		if not meshes.has(size):
			var box := BoxMesh.new()
			box.size = size
			meshes[size] = box
		mesh.mesh = meshes[size]
		mesh.position.y = size.y*.5
		if not materials.has(data.color):
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(data.color)
			mat.roughness = .93
			materials[data.color] = mat
		mesh.material_override = materials[data.color]
		visual.add_child(mesh)
		mesh.visibility_range_end = 900 if size.y>12 else 380
		mesh.visibility_range_end_margin = 24
	else:
		apply_ranges(visual,size)
		# This is a shell-only slot, not the shared raw reference also used by
		# the chop shops. Preserve the original faction extension and its posts.
		if item.asset_tag=="landmark.red_rocket" and path=="res://archive/landmark/red_rocket.glb":
			preload("res://world/comanche.gd").new().dress_station_extension(body)
	if item.collision!="none" and not (original_mission and item.asset_tag=="landmark.cloister"):
		var hit := CollisionShape3D.new()
		if not shapes.has(size):
			var shape := BoxShape3D.new()
			shape.size = size
			shapes[size] = shape
		hit.position.y = size.y*.5
		hit.shape = shapes[size]
		body.add_child(hit)
	var pose: Dictionary = item.get("transform",{})
	body.rotation.y = deg_to_rad(pose.get("rot_y",0))
	var scale_xyz: Array = pose.get("scale",[1,1,1])
	body.scale = Vector3(scale_xyz[0],scale_xyz[1],scale_xyz[2])
	return body


static func apply_ranges(visual: Node3D, size: Vector3) -> void:
	for part: GeometryInstance3D in visual.find_children("*","GeometryInstance3D",true,false):
		# A near/far pair can share a visibility parent. Clamping the far
		# layer below its start makes the whole assembly disappear at handoff.
		if part.visibility_range_begin>0 or part.visibility_range_end>0 or not part.visibility_parent.is_empty():
			continue
		part.visibility_range_end = 900 if size.y>12 else 380
		part.visibility_range_end_margin = 24


# Preserve the existing hero collision, baked asset and gameplay verbs until
# a reviewed drop-in replaces the visual. Yard bodies have centered pivots.
func bind_existing(body: Node3D, key: String, code: String, size: Vector3) -> void:
	var item := spec(key,size,Color.GRAY,body.name)
	item.ls_tag = code
	item.instance_id = "boneyard_"+key.get_slice(".",1)
	var path := lookup(item)
	tag(body,item,path)
	if path.is_empty():
		return
	var model := load(path) as PackedScene
	if not model:
		return
	for mesh: MeshInstance3D in body.find_children("*","MeshInstance3D",true,false):
		mesh.hide()
	var pivot := Node3D.new()
	pivot.name = "VisualRoot"
	pivot.position.y = -size.y*.5
	body.add_child(pivot)
	pivot.add_child(model.instantiate())


func equip_actor(actor: CharacterBody3D, spec_data: Dictionary) -> void:
	var shell := create(spec_data)
	var visual := shell.get_node("VisualRoot")
	shell.remove_child(visual)
	actor.add_child(visual)
	visual.set_meta("profile",SkeletonProfileHumanoid.new())
	for key: StringName in shell.get_meta_list():
		actor.set_meta(key,shell.get_meta(key))
	var hit := actor.get_child(0) as CollisionShape3D
	var box := shell.get_child(0) as CollisionShape3D
	hit.shape = box.shape
	hit.position = box.position
	shell.free()
