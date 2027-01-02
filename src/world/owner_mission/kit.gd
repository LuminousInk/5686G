extends "res://world/civic.gd"

# Mission-only original Astra presentation. Current non-Mission kits remain untouched.
const Banner = preload("res://world/cities/river_standard.gd")
static var original_templates := {}
static var original_materials := {}
static var iron_material: ShaderMaterial
static func selected() -> bool:
	return OS.has_feature("owner_original_mission") or (OS.has_feature("editor") and OS.get_environment("LONESTAR_ORIGINAL_MISSION")=="1")

const ORIGINAL_SLOTS := {
	"mission_mission_facade_00":"mission_facade",
	"mission_bell_tower_01":"bell_tower",
	"mission_cloister_02":"cloister",
	"mission_cloister_03":"cloister",
}

static func original_slot(id: String, kind: String) -> bool:
	return ORIGINAL_SLOTS.has(id) and ORIGINAL_SLOTS[id]==kind

func prepare(id: String,kind: String,size: Vector3,_title: String) -> void:
	slot = id
	preload("res://world/owner_mission/shape.gd").new().build(self,kind,size)
	if kind=="mission_facade":
		preload("res://world/owner_mission/frontage.gd").new().detail(self,kind)

func publish(root: Node3D,kind: String,size: Vector3,steps: Variant=null) -> void:
	if kind=="mission_facade":
		for side in [-1,1]:
			var call_banner: Callable = Banner.hang.bind(root,Vector3(2.93*side,9.816,5.93),0.,1.39,5.69,2+side)
			if steps==null: call_banner.call()
			else: steps.append(call_banner)
	elif kind=="bell_tower":
		var bell_banner: Callable = Banner.hang.bind(root,Vector3(-.39,13.81,3.73),0.,3.24,7.65,4)
		if steps==null: bell_banner.call()
		else: steps.append(bell_banner)
	super.publish(root,kind,size,steps)

func template(style: String) -> Mesh:
	if style.begins_with("outcrop") or style.begins_with("scree"):
		return preload("res://world/owner_mission/rocks.gd").build(int(style.right(1)),style.begins_with("scree"))
	if style=="star":
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(0,star_points.size(),3):
			var p := star_points[i]
			st.set_normal((star_points[i+2]-p).cross(star_points[i+1]-p).normalized())
			for j in 3:
				st.add_vertex(star_points[i+j])
		return st.commit()
	if original_templates.has(style):
		return original_templates[style]
	if style=="sprig":
		var sprig := QuadMesh.new()
		original_templates[style] = sprig
	elif style=="bough":
		var limb := CylinderMesh.new()
		limb.height = 1.
		limb.radial_segments = 6
		limb.rings = 0
		limb.top_radius = .31
		original_templates[style] = limb
	elif style in ["round","beacon","calotte","roof"]:
		var sphere := SphereMesh.new()
		sphere.radial_segments = 10 if style in ["round","beacon"] else 32
		sphere.rings = 5 if style in ["round","beacon"] else 12
		sphere.is_hemisphere = style in ["calotte","roof"]
		if style=="roof":
			sphere.radius = 5.67
			sphere.height = 5.65
		original_templates[style] = sphere
	elif style in ["drum","patinated"]:
		var drum := CylinderMesh.new()
		drum.height = 1
		drum.radial_segments = 16
		drum.rings = 0
		original_templates[style] = drum
	else:
		original_templates[style] = BoxMesh.new()
	return original_templates[style]


func material(style: String) -> Material:
	if original_materials.has(style):
		return original_materials[style]
	var mat: Material
	if style.begins_with("outcrop") or style.begins_with("scree"):
		return preload("res://world/owner_mission/rocks.gd").material()
	if style in ["steel","patinated"]:
		mat = original_iron()
	elif style in ["spall","flaking"]:
		var bank := ShaderMaterial.new()
		bank.shader = preload("res://world/cities/river_spall.gdshader")
		bank.set_shader_parameter("plaster",preload("res://world/materials/damaged_plaster_height.webp"))
		bank.set_shader_parameter("normal_scan",preload("res://world/materials/damaged_plaster_normal.webp"))
		bank.set_shader_parameter("damp",preload("res://world/materials/dirty_concrete_height.webp"))
		bank.set_shader_parameter("brick",preload("res://world/materials/brick_wall_07_height.webp"))
		if style=="flaking":
			bank.set_shader_parameter("water_level",-1000.)
		mat = bank
	elif style=="timber":
		var timber := ShaderMaterial.new()
		timber.shader = preload("res://world/rangers/lumber.gdshader")
		timber.set_shader_parameter("wear",preload("res://world/materials/dirty_concrete_height.webp"))
		timber.set_shader_parameter("spall",preload("res://world/materials/damaged_plaster_normal.webp"))
		mat = timber
	elif style=="sprig":
		var shrub := StandardMaterial3D.new()
		shrub.vertex_color_use_as_albedo = true
		shrub.texture_repeat = false
		shrub.cull_mode = BaseMaterial3D.CULL_DISABLED
		shrub.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		shrub.alpha_scissor_threshold = .29
		const Wood = preload("res://world/woodland.gd")
		if not Wood.coverage:
			Wood.coverage = preload("res://world/brush_mask.gd").new().generate()
		shrub.albedo_texture = Wood.coverage
		shrub.uv1_scale.y = -1.
		shrub.uv1_offset.y = 1.
		mat = shrub
	elif style in ["lamp","beacon"]:
		var bulb := StandardMaterial3D.new()
		bulb.vertex_color_use_as_albedo = true
		bulb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bulb.albedo_color *= 2.15 if style=="beacon" else 1.15
		mat = bulb
	else:
		var finish := ShaderMaterial.new()
		finish.shader = preload("res://world/owner_mission/patina.gdshader")
		var surface := "brick" if style=="brick" else "concrete"
		finish.set_shader_parameter("stone",load("res://rendering/materials/"+surface+"_color.png"))
		finish.set_shader_parameter("grit",load("res://rendering/materials/"+surface+"_normal.png"))
		finish.set_shader_parameter("fired",style=="brick")
		mat = finish
	original_materials[style] = mat
	return mat


static func original_iron() -> ShaderMaterial:
	if not iron_material:
		iron_material = ShaderMaterial.new()
		iron_material.shader = preload("res://world/oxidation.gdshader")
		iron_material.set_shader_parameter("corrosion",preload("res://rendering/materials/iron_color.png"))
		iron_material.set_shader_parameter("scars",preload("res://rendering/materials/iron_normal.png"))
		iron_material.set_shader_parameter("wear",preload("res://world/materials/wash.png"))
	return iron_material


func add_sign(root: Node3D, spec: Array) -> void:
	var sign := Label3D.new()
	sign.position = spec[0]
	sign.pixel_size = spec[1]
	sign.font_size = spec[2]
	sign.outline_size = 6
	sign.modulate = spec[3]
	sign.text = spec[4]
	if spec.size()>5:
		sign.rotation.y = spec[5]
	sign.visibility_range_end = 165
	root.add_child(sign)



func add_hits(root: Node3D, first: int) -> void:
	for index in range(first,mini(first+4,boxes.size())):
		var spec: Array = boxes[index]
		var hit := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = spec[1]
		hit.position = spec[0]
		if spec.size()>2:
			hit.basis = spec[2]
		hit.shape = shape
		root.get_parent().add_child(hit)



func add_group(root: Node3D, kind: String, size: Vector3, style: String) -> void:
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_colors = true
	mesh.mesh = template(style)
	mesh.instance_count = batches[style].size()/16
	mesh.buffer = batches[style]
	var group := MultiMeshInstance3D.new()
	group.name = "Masonry"
	group.multimesh = mesh
	group.material_override = material(style)
	root.add_child(group)
	group.visibility_range_end = 1650 if size.y>=14 or kind=="shattered_crown" else 430
	if kind=="wayfinding":
		group.visibility_range_end = 570.
	elif style=="sprig":
		group.visibility_range_end = 215.
	group.visibility_range_end_margin = 35


