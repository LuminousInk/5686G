extends RefCounted

const Civic = preload("res://world/civic.gd")
const ScarletImport = preload("res://private_preview/scarlet_r024_import.gd")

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
var scarlet_r024_ready := false
var scarlet_import_only := false


func _init(manifest: Dictionary) -> void:
	# Prepare exact optional owner Scarlet on main thread before world lookup tables.
	scarlet_import_only = not FileAccess.file_exists(ScarletImport.RAW)
	scarlet_r024_ready = ScarletImport.prepare()
	slots = manifest.slots
	references = manifest.references
	# Build once. Sector workers only read these tables. Exported PCKs can
	# contain an imported resource without the original .glb source file.
	for folder: String in ["res://archive","res://assets/archive"]:
		if DirAccess.dir_exists_absolute(folder):
			scan(folder)
	# The imported source belongs only to eden_scarlet_16. Never advertise it
	# through generic reference/slot fallbacks. The current raw gate remains intact.
	if scarlet_import_only:
		mounted.erase(ScarletImport.RAW)
	for key: String in slots:
		var path: String = slots[key].get("mesh_path","")
		if path.ends_with(".glb") and (mounted.has(path) or ("archive/" not in path and ResourceLoader.exists(path,"PackedScene"))):
			mounted[path] = true
			slot_paths[key] = path
	for code: String in references:
		var path := "res://assets/archive/"+code+".glb"
		if mounted.has(path):
			reference_paths[code] = path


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
		if scarlet_r024_ready and item.get("asset_tag","")=="npc.scarlet" and item.get("ls_tag","")=="LS-C7D93B1BA2" and prepared==ScarletImport.RAW and ResourceLoader.exists(prepared,"PackedScene"):
			return prepared
		return ""
	if mounted.is_empty():
		return ""
	var direct: String = item.mesh_path
	if scarlet_import_only and direct==ScarletImport.RAW:
		return ""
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
	body.set_meta("label",data.label)
	if path=="" and item.id.begins_with("capitol_") and preload("res://world/south/congress.gd").seat(item,body,visual,steps):
		return body
	if path=="" and item.asset_tag in ["landmark.red_rocket","vehicle.comanche_buggy","landmark.chop_shop"]:
		preload("res://world/comanche.gd").new().dress(body,item.asset_tag)
	elif path=="" and Civic.supports(item.asset_tag.get_slice(".",1)):
		var kit: Civic = item.get("prepared_civic")
		var kind: String = item.asset_tag.get_slice(".",1)
		if not kit:
			kit = Civic.new()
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
		for part: GeometryInstance3D in visual.find_children("*","GeometryInstance3D",true,false):
			part.visibility_range_end = 900 if size.y>12 else 380
			part.visibility_range_end_margin = 24
	if item.collision!="none":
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
