extends RefCounted

var slots: Dictionary
var references: Dictionary
var sequence := 0
var materials := {}
var inventory := {}


func _init(manifest: Dictionary) -> void:
	slots = manifest.slots
	references = manifest.references


func lookup(item: Dictionary) -> String:
	var code: String = item.get("ls_tag","")
	var local := "res://assets/archive/"+code+".glb" if references.has(code) else ""
	for path: String in [item.mesh_path,local,slots.get(item.archive_key,{}).get("mesh_path",""),
			slots.get(item.asset_tag,{}).get("mesh_path","")]:
		if path.begins_with("res://") and not ".." in path and path.ends_with(".glb") and ResourceLoader.exists(path,"PackedScene"):
			return path
	return ""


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
	var path := lookup(item)
	if path!="":
		var model := load(path) as PackedScene
		if model:
			visual.add_child(model.instantiate())
		else:
			path = ""
	tag(body,item,path)
	body.set_meta("label",data.label)
	if path=="":
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = size
		mesh.mesh = box
		mesh.position.y = size.y*.5
		if not materials.has(data.color):
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(data.color)
			mat.roughness = .93
			materials[data.color] = mat
		mesh.material_override = materials[data.color]
		visual.add_child(mesh)
	for part in visual.find_children("*","GeometryInstance3D",true,false):
		part.visibility_range_end = 900 if size.y>12 else 380
		part.visibility_range_end_margin = 24
	if item.collision!="none":
		var hit := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		hit.position.y = size.y*.5
		hit.shape = shape
		body.add_child(hit)
	var pose: Dictionary = item.get("transform",{})
	body.rotation.y = deg_to_rad(pose.get("rot_y",0))
	var scale_xyz: Array = pose.get("scale",[1,1,1])
	body.scale = Vector3(scale_xyz[0],scale_xyz[1],scale_xyz[2])
	return body
