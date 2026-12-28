extends RefCounted

const Bindings = preload("res://world/stock_bindings.gd")
const Civic = preload("res://world/civic.gd")
const StateHouse = preload("res://world/cities/state_house.gd")

var slots: Dictionary
var references: Dictionary
var sequence := 0
var mounted := {}
var meshes := {}
var shapes := {}
var materials := {}
var inventory := {}


func _init(manifest: Dictionary) -> void:
	slots = manifest.slots
	references = manifest.references
	# Avoid filesystem probes during a sector's publication slice.
	for folder in ["res://archive","res://assets/archive"]:
		scan(folder)


func scan(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for file in DirAccess.get_files_at(folder):
		var path := folder.path_join(file.trim_suffix(".import"))
		if path.ends_with(".glb") and ResourceLoader.exists(path,"PackedScene"):
			mounted[path] = true
	for child in DirAccess.get_directories_at(folder):
		scan(folder.path_join(child))


func lookup(item: Dictionary) -> String:
	var code: String = item.get("ls_tag","")
	var slot: Dictionary = slots.get(item.archive_key,{})
	var tier: String = references.get(code,{}).get("tier","")
	var exact: Array = []
	if not code.is_empty():
		for root in ["res://assets/archive/","res://archive/"]:
			exact.append(root+code+".glb")
	var direct: Array = [item.mesh_path,slot.get("mesh_path",""),
		slots.get(item.asset_tag,{}).get("mesh_path","")]
	var candidates := exact+direct if tier in ["A-HOLD","B"] else direct+exact
	candidates.append(slot.get("cc0_path",""))
	for path: String in candidates:
		if mounted.has(path) or (not "archive/" in path and path.ends_with(".glb") and ResourceLoader.exists(path,"PackedScene")):
			return path
	return ""


# Measure in pivot space before attaching the model to the scene tree.
func mount(pivot: Node3D, model: PackedScene, size: Vector3) -> bool:
	var instance := model.instantiate()
	if not instance is Node3D:
		instance.free()
		return false
	var holder := Node3D.new()
	holder.add_child(instance)
	var bounds := AABB()
	var found := false
	for mesh: MeshInstance3D in holder.find_children("*","MeshInstance3D",true,false):
		if not mesh.mesh:
			continue
		var transform := mesh.transform
		var node := mesh.get_parent()
		while node != holder:
			if node is Node3D:
				transform = node.transform*transform
			node = node.get_parent()
		var box: AABB = transform*mesh.get_aabb()
		bounds = bounds.merge(box) if found else box
		found = true
	if not found or not bounds.size.is_finite() or bounds.size[bounds.size.min_axis_index()]<=.00001:
		holder.free()
		return false
	var ratio := size/bounds.size
	var factor := minf(ratio.x,minf(ratio.y,ratio.z))
	holder.scale = Vector3.ONE*factor
	holder.position = -Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*factor
	pivot.add_child(holder)
	return true


func tag(body: Node, item: Dictionary, path: String) -> void:
	for key in ["asset_tag","archive_key","mesh_path"]:
		body.set_meta(key,item[key])
	sequence += 1
	body.set_meta("instance_id",item.get("instance_id",str(item.id)+"_"+str(sequence)))
	var code: String = item.get("ls_tag","")
	if references.has(code):
		body.set_meta("ls_tag",code)
		for key in ["provider_id","source_url","tier"]:
			body.set_meta(key,references[code][key])
	body.set_meta("placeholder_pending",path.is_empty())
	body.set_meta("resolved_path",path)
	if path.begins_with("res://archive/cc0/"):
		body.set_meta("resolved_tier","C")
		body.set_meta("resolved_source",slots.get(item.archive_key,{}).get("cc0_source",""))
	body.set_meta("fallback_greybox",item.fallback_greybox)
	inventory[item.asset_tag] = path


func spec(key: String, size: Vector3, color: Color, label: String) -> Dictionary:
	var archive := key.replace(".","/")
	return {"id":key.replace(".","_"),"asset_tag":key,"archive_key":archive,
		"mesh_path":"res://archive/"+archive+".glb","collision":"static_box",
		"fallback_greybox":{"size":[size.x,size.y,size.z],"color":color.to_html(false),"label":label,"shape":"box"}}


func create(item: Dictionary) -> Node3D:
	var data: Dictionary = item.fallback_greybox
	var size: Vector3 = Vector3(data.size[0],data.size[1],data.size[2])
	var body := StaticBody3D.new()
	body.name = item.id
	var visual := Node3D.new()
	visual.name = "VisualRoot"
	body.add_child(visual)
	if item.asset_tag.begins_with("npc."):
		visual.rotation.y = PI
	if StateHouse.install(item,body,visual):
		tag(body,item,StateHouse.PATH)
		body.set_meta("label",data.label)
		return body
	var path: String = Bindings.apply(visual,item)
	if path.is_empty():
		path = item.resolved if item.has("resolved") else lookup(item)
		if path!="":
			var model := (item.prefetched if item.has("prefetched") else load(path)) as PackedScene
			if not model or not mount(visual,model,size):
				path = ""
	else:
		match item.asset_tag:
			"prop.vertibird_wreck": size = Vector3(3.17,2.46,9.1)
			"prop.clinic": size = Vector3(3.8,1.08,1.65)
			"prop.war_rig": size = Vector3(3.27,3.,11.35)
	tag(body,item,path)
	body.set_meta("label",data.label)
	if path=="" and item.asset_tag in ["landmark.red_rocket","vehicle.comanche_buggy","landmark.chop_shop"]:
		preload("res://world/comanche.gd").new().dress(body,item.asset_tag)
	elif path=="" and item.get("instance_id","") in Civic.Waterworks.BANK:
		var bank := Civic.new()
		bank.slot = item.id
		Civic.Waterworks.new().salvage(bank,item.instance_id,size)
		bank.publish(visual,"shore",size)
	elif path=="" and Civic.supports(item.asset_tag.get_slice(".",1)):
		var kit = item.get("prepared_civic")
		var kind: String = item.asset_tag.get_slice(".",1)
		if not kit:
			kit = Civic.new()
			kit.prepare(item.id,kind,size,data.label)
		kit.publish(visual,kind,size)
		if kind=="vertibird_wreck":
			size = Vector3(3.17,2.46,10.4)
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
		for part in visual.find_children("*","GeometryInstance3D",true,false):
			part.visibility_range_end = 900 if size.y>12 else 380
			part.visibility_range_end_margin = 24
	# A solid bounding box would seal the walk under the arches. Mounted
	# replacements keep the normal collision unless they also supply a kit.
	var fitted: bool = path.is_empty() and item.asset_tag in ["prop.scrap_ramp","landmark.cloister"]
	if item.collision!="none" and not fitted:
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
	var pivot := Node3D.new()
	var path := preload("res://world/garage.gd").fit(pivot,key)
	if path.is_empty():
		path = lookup(item)
		var model := load(path) as PackedScene if not path.is_empty() else null
		if not model or not mount(pivot,model,size):
			pivot.free()
			tag(body,item,"")
			return
	tag(body,item,path)
	for mesh in body.find_children("*","MeshInstance3D",true,false):
		mesh.hide()
	pivot.name = "VisualRoot"
	pivot.position.y = -size.y*.5
	body.add_child(pivot)


func equip_actor(actor: CharacterBody3D, spec_data: Dictionary) -> void:
	var shell := create(spec_data)
	var visual := shell.get_node("VisualRoot")
	shell.remove_child(visual)
	actor.add_child(visual)
	visual.set_meta("profile",SkeletonProfileHumanoid.new())
	for key in shell.get_meta_list():
		actor.set_meta(key,shell.get_meta(key))
	var hit := actor.get_child(0) as CollisionShape3D
	var box := shell.get_child(0) as CollisionShape3D
	hit.shape = box.shape
	hit.position = box.position
	shell.free()
