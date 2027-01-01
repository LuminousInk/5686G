extends RefCounted

# Each assembly belongs to exactly one replaceable slot. Only its trim is batched.
const Occupation = preload("res://world/cities/occupation.gd")
const KINDS := ["canal_bed","canal_arch","canal_span","capitol_dome","capitol_wing","capitol_column","ut_tower",
	"mission_facade","bell_tower","cloister","stockyards_arch","neon_sign",
	"mireles_shop","harkins_shop","navarro_shop","mireles_wall","harkins_wall",
	"navarro_wall","tower_americas","robco_dome","reunion_tower","shattered_crown"]
static func supports(kind: String) -> bool:
	return kind in KINDS or kind in Occupation.TYPES


const STONE := "dfc194"
const PINK := "d69679"
const DARK := "282b2b"
const COPPER := "4f8076"
const RUST := "ab5537"
const GOLD := "fdb64c"
static var materials := {}
var batches := {}
var slot: String
var boxes := []
var labels := []
var lift := 0.
var star_points := PackedVector3Array()
var humanoid := false
static var templates := {}


# Workers pack rows without touching the scene tree, physics or RenderingServer.
func place(style: String, p: Vector3, dimensions: Vector3, tone: String, basis := Basis.IDENTITY) -> void:
	p.y += lift
	var b := basis*Basis.from_scale(dimensions)
	var c := Color(tone)
	if not batches.has(style):
		batches[style] = PackedFloat32Array()
	batches[style].append_array(PackedFloat32Array([b.x.x,b.y.x,b.z.x,p.x,
		b.x.y,b.y.y,b.z.y,p.y,b.x.z,b.y.z,b.z.z,p.z,c.r,c.g,c.b,1.]))


func template(style: String) -> Mesh:
	if style=="star":
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(0,star_points.size(),3):
			var p := star_points[i]
			st.set_normal((star_points[i+2]-p).cross(star_points[i+1]-p).normalized())
			for j in 3:
				st.add_vertex(star_points[i+j])
		return st.commit()
	if templates.has(style):
		return templates[style]
	if style=="sprig":
		var sprig := QuadMesh.new()
		templates[style] = sprig
	elif style=="bough":
		var limb := CylinderMesh.new()
		limb.height = 1.
		limb.radial_segments = 6
		limb.rings = 0
		limb.top_radius = .31
		templates[style] = limb
	elif style in ["round","beacon","calotte","roof"]:
		var sphere := SphereMesh.new()
		sphere.radial_segments = 10 if style in ["round","beacon"] else 32
		sphere.rings = 5 if style in ["round","beacon"] else 12
		sphere.is_hemisphere = style in ["calotte","roof"]
		if style=="roof":
			sphere.radius = 5.67
			sphere.height = 5.65
		templates[style] = sphere
	elif style=="drum":
		var drum := CylinderMesh.new()
		drum.height = 1
		drum.radial_segments = 16
		drum.rings = 0
		templates[style] = drum
	else:
		templates[style] = BoxMesh.new()
	return templates[style]


func material(style: String) -> Material:
	if materials.has(style):
		return materials[style]
	var mat: Material
	if style=="sprig":
		var shrub := StandardMaterial3D.new()
		shrub.vertex_color_use_as_albedo = true
		shrub.texture_repeat = false
		shrub.cull_mode = BaseMaterial3D.CULL_DISABLED
		shrub.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		shrub.alpha_scissor_threshold = .29
		shrub.backlight_enabled = true
		shrub.backlight = Color(.15,.14,.06)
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
		finish.shader = preload("res://world/cities/patina.gdshader")
		var paint := preload("res://rendering/materials/concrete_color.png")
		var detail := preload("res://rendering/materials/concrete_normal.png")
		var orm := preload("res://rendering/materials/concrete_orm.png")
		if style=="brick":
			paint = preload("res://rendering/materials/brick_color.png")
			detail = preload("res://rendering/materials/brick_normal.png")
			orm = preload("res://rendering/materials/brick_orm.png")
		elif style=="enamel":
			paint = preload("res://rendering/materials/iron_color.png")
			detail = preload("res://rendering/materials/iron_normal.png")
			orm = preload("res://rendering/materials/iron_orm.png")
			finish.set_shader_parameter("enamel",true)
		finish.set_shader_parameter("stone",paint)
		finish.set_shader_parameter("grit",detail)
		finish.set_shader_parameter("orm",orm)
		finish.set_shader_parameter("fired",style=="brick")
		finish.set_shader_parameter("boxed",not style in ["star","round","calotte","roof","drum","bough"])
		mat = finish
	materials[style] = mat
	return mat


func prepare(id: String, kind: String, size: Vector3, title: String) -> void:
	slot = id
	match kind:
		"canal_bed","canal_arch","canal_span":
			preload("res://world/cities/paseo.gd").new().build(self,kind)
		"capitol_dome","capitol_column","capitol_wing","ut_tower":
			preload("res://world/cities/capitol.gd").new().build(self,kind,size)
		"mission_facade","bell_tower","cloister","tower_americas":
			preload("res://world/cities/mission.gd").new().build(self,kind,size)
		"robco_dome":
			block(size,DARK)
			for y in range(3,int(size.y),6):
				place("stone",Vector3.UP*y,Vector3(size.x+.4,.7,size.z+.8),RUST)
			for x in [-7,7]:
				place("stone",Vector3(x,size.y*.5,4.6),Vector3(.9,size.y,.9),STONE)
			place("lamp",Vector3(0,size.y-2,4.6),Vector3(12,.24,.24),GOLD)
		_ when kind in Occupation.TYPES:
			Occupation.new().build(self,kind,size)
		_:
			preload("res://world/cities/metroplex.gd").new().build(self,kind,size,title)
	if kind in ["capitol_dome","mission_facade","stockyards_arch","reunion_tower"]:
		preload("res://world/cities/frontage.gd").new().detail(self,kind)


func publish(root: Node3D, kind: String, size: Vector3, steps: Variant = null) -> void:
	var work: Array = [] if steps==null else steps
	# Retain the worker-prepared kit until the last chunk has mounted.
	root.set_meta("publication_kit",self)
	if humanoid:
		root.set_meta("profile",SkeletonProfileHumanoid.new())
	if kind=="canal_bed":
		preload("res://world/cities/paseo.gd").water(root)
	for spec: Array in labels:
		work.append(add_sign.bind(root,spec))
	for i in range(0,boxes.size(),4):
		work.append(add_hits.bind(root,i))
	for style: String in batches:
		work.append(add_group.bind(root,kind,size,style))
	work.append(root.remove_meta.bind("publication_kit"))
	if steps==null:
		for action: Callable in work:
			action.call()


func add_sign(root: Node3D, spec: Array) -> void:
	var sign := Label3D.new()
	sign.position = spec[0]
	sign.pixel_size = spec[1]
	sign.font_size = spec[2]
	sign.outline_size = 6
	sign.modulate = spec[3]
	sign.text = spec[4]
	sign.visibility_range_end = 165
	root.add_child(sign)



func add_hits(root: Node3D, first: int) -> void:
	for index in range(first,mini(first+4,boxes.size())):
		var spec: Array = boxes[index]
		var hit := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = spec[1]
		hit.position = spec[0]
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
	if style=="sprig":
		group.visibility_range_end = 146
	group.visibility_range_end_margin = 35


func block(size: Vector3, tone: String, style := "stone") -> void:
	place(style,Vector3.UP*(size.y*.5-1),size+Vector3.UP*2,tone)
	for y in [size.y-.6,size.y]:
		place("stone",Vector3.UP*y,size*Vector3(1,0,1)+Vector3(.65,.32,.65),tone)
