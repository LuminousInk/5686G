extends RefCounted

# Optional owner kit. No character clip is authored or overridden here. Models
# expose their existing Watch and March clips and a common parcel socket.
const ROOT := "res://texas_people/"
const PACK := "LoneStarPeople.pck"
const Stock = preload("res://world/model_stock.gd")
const Contact = preload("res://world/contact_patch.gd")
static var bundles := {}
const TRUCKS := ["water","ammo","cargo"]
static var records := {}
static var checked := false


static func ready() -> bool:
	if checked:
		return not records.is_empty()
	checked = true
	var sources: Array[String] = ["res://archive/private","user://"]
	if not OS.has_feature("editor"):
		sources.push_front(OS.get_executable_path().get_base_dir())
	elif OS.has_environment("LONESTAR_MODELS"):
		sources.push_front(OS.get_environment("LONESTAR_MODELS"))
	for dir: String in sources:
		var path := dir.path_join(PACK)
		if FileAccess.file_exists(path) and ProjectSettings.load_resource_pack(ProjectSettings.globalize_path(path),false):
			break
	if not FileAccess.file_exists(ROOT+"index.json"):
		return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"index.json"))
	if not data is Dictionary or data.get("version")!=1 or not data.get("models") is Dictionary:
		push_warning("Unsupported people kit")
		return false
	Stock.register_textures(data.get("textures",{}),ROOT)
	for key: String in data.models:
		var row: Dictionary = data.models[key]
		if not key.is_valid_filename() or key.begins_with(".") or row.get("min",[]).size()!=3 or row.get("max",[]).size()!=3:
			continue
		if row.get("kind","") in ["prop","person"] and ResourceLoader.exists(ROOT+"models/"+key+".glb","PackedScene"):
			records[key] = row
	print("Lone Star • ",records.size()," people, loadouts and supplies indexed")
	return not records.is_empty()


static func place(parent: Node3D,key: String,at: Vector3,yaw := 0.,factor := 1.,distance := 150.) -> Node3D:
	if not ready() or not records.has(key):
		return null
	var scene := load(ROOT+"models/"+key+".glb") as PackedScene
	if not scene:
		return null
	var model := scene.instantiate() as Node3D
	var row: Dictionary = records[key]
	var pivot := Node3D.new()
	pivot.name = key
	pivot.set_meta("crew_asset",key)
	pivot.position = at
	pivot.rotation.y = yaw
	pivot.scale = Vector3.ONE*factor
	var low := Vector3(row.min[0],row.min[1],row.min[2])
	var high := Vector3(row.max[0],row.max[1],row.max[2])
	var centered := (low+high)*.5
	var person: bool = row.kind=="person"
	if person or key in TRUCKS:
		centered = Vector3.ZERO
	model.position -= Vector3(centered.x,low.y,centered.z)
	pivot.add_child(model)
	parent.add_child(pivot)
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		mesh.visibility_range_end = distance
		mesh.visibility_range_end_margin = distance*.08
		mesh.extra_cull_margin = 1. if person else .25
		if key in TRUCKS:
			mesh.material_override = weather(mesh.name.begins_with("Tire"))
	pivot.set_meta("crew_bounds",(high-low)*factor)
	if person:
		Contact.add(pivot,22,high-low)
	elif key in TRUCKS:
		Contact.add(pivot,39,high-low)
	return pivot


static func person(parent: Node3D,key: String,phase: int,walking := false,loadout := "") -> Node3D:
	var height := .96+.009*posmod(phase,8)
	var model := place(parent,key,Vector3.ZERO,0.,height,166.)
	if not model:
		return null
	var clip := Stock.cycle(model,"March" if walking else "Watch",.91+posmod(phase,17)*.011,0.)
	if clip:
		clip.seek(clip.current_animation_length*posmod(phase,97)/97.,true)
		model.set_meta("clip",model.get_path_to(clip))
	if key.begins_with("porter-"):
		parcel(model,loadout)
	return model


static func pace(model: Node3D,walking: bool,rate := 1.) -> void:
	if not is_instance_valid(model) or not model.has_meta("clip"):
		return
	var anim: AnimationPlayer = model.get_node(model.get_meta("clip"))
	var next := &"March" if walking else &"Watch"
	if anim.current_animation!=next and anim.has_animation(next):
		anim.play(next,.18)
	anim.speed_scale = rate


static func parcel(model: Node3D,loadout: String) -> void:
	var rigs := model.find_children("*","Skeleton3D",true,false)
	if rigs.is_empty() or rigs[0].find_bone("Weapon")==-1:
		return
	var holder := BoneAttachment3D.new()
	rigs[0].add_child(holder)
	holder.bone_name = "Weapon"
	var crate := Node3D.new()
	crate.position = Vector3(.125,.003,.073)
	crate.rotation.z = .16
	holder.add_child(crate)
	var parcels := {"parts":61,"case":71,"power":63,"food":68}
	if parcels.has(loadout):
		var slot: int = parcels[loadout]
		var span := .302 if slot!=63 else .21
		var base := Vector3(0,-Stock.dimensions(slot,span).y*.5,0)
		if Stock.place(crate,slot,base,0.,span,45.):
			return
	var colour := "d3c5a2" if loadout=="aid" else ("4f675b" if loadout=="power" else "85592e")
	if not bundles.has(colour):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		block(tool,Vector3.ZERO,Vector3(.284,.174,.191),colour)
		for side: float in [-1.,1.]:
			block(tool,Vector3(side*.097,0,0),Vector3(.021,.183,.203),"514537")
			block(tool,Vector3(0,side*.076,0),Vector3(.293,.028,.199),colour)
		if loadout=="aid":
			block(tool,Vector3(0,0,.098),Vector3(.034,.106,.009),"983921")
			block(tool,Vector3(0,0,.098),Vector3(.106,.034,.01),"983921")
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.roughness = .8
		tool.set_material(paint)
		bundles[colour] = tool.commit()
	var box := MeshInstance3D.new()
	box.mesh = bundles[colour]
	box.visibility_range_end = 64.
	crate.add_child(box)


static func block(tool: SurfaceTool,center: Vector3,extent: Vector3,tone: String) -> void:
	var cube := BoxMesh.new()
	cube.size = extent
	var verts := cube.get_mesh_arrays()
	for k: int in verts[Mesh.ARRAY_INDEX]:
		tool.set_normal(verts[Mesh.ARRAY_NORMAL][k])
		tool.set_color(Color(tone))
		tool.add_vertex(center+verts[Mesh.ARRAY_VERTEX][k])


static var finishes := {}


static func weather(tire: bool) -> Material:
	if not finishes.has(tire):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://world/population/freight.gdshader")
		mat.set_shader_parameter("tire",tire)
		mat.set_shader_parameter("scars",preload("res://world/materials/ground037_alb_ht.webp"))
		mat.set_shader_parameter("oxide",preload("res://rendering/materials/iron_color.png"))
		mat.set_shader_parameter("flats",preload("res://rendering/materials/iron_normal.png"))
		mat.set_shader_parameter("grit",preload("res://world/materials/wash.png"))
		finishes[tire] = mat
	return finishes[tire]
