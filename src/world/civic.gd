extends RefCounted

# Each assembly belongs to exactly one replaceable slot. Only its trim is batched.
const Works = preload("res://world/oilworks.gd")
const Landmarks = preload("res://world/cities/landmark_kit.gd")
const Occupation = preload("res://world/cities/occupation.gd")
const RoundRock = preload("res://world/towns/round_rock.gd")
const Shelter = preload("res://world/towns/shelter.gd")
const Airfields = preload("res://world/towns/airfields.gd")
const Speedway = preload("res://world/towns/speedway.gd")
const Hall = preload("res://world/towns/gruene.gd")
const Waterworks = preload("res://world/towns/waterworks.gd")
const Plaza = preload("res://world/towns/travel_plaza.gd")
const Wattz = preload("res://world/towns/wattz.gd")
const Robotics = preload("res://world/towns/arena.gd")
const Station = preload("res://world/towns/power_station.gd")
const TOWNS := [RoundRock,Shelter,Airfields,Speedway,Hall,Waterworks,Plaza,Wattz,Robotics,Station]
const KINDS := ["humvee","radar","refinery_plans",
	"vertibird_wreck","canal_bed","canal_arch","canal_span","capitol_dome","capitol_wing","capitol_column","ut_tower",
	"mission_facade","bell_tower","cloister","stockyards_arch","neon_sign",
	"mireles_shop","harkins_shop","navarro_shop","mireles_wall","harkins_wall",
	"navarro_wall","tower_americas","reunion_tower","shattered_crown"]
static func supports(kind: String) -> bool:
	for works in TOWNS:
		if kind in works.TYPES:
			return true
	return kind in KINDS or kind in Works.TYPES or kind in Occupation.TYPES or kind in Landmarks.TYPES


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
	if style.begins_with("outcrop") or style.begins_with("scree"):
		return preload("res://world/sediment.gd").build(int(style.right(1)),style.begins_with("scree"))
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
	if style=="cooler_shell":
		templates[style] = Station.profile()
	elif style=="sprig":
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
	elif style in ["drum","patinated"]:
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
	if style.begins_with("outcrop") or style.begins_with("scree"):
		return preload("res://world/sediment.gd").material()
	if style in ["steel","patinated"]:
		mat = preload("res://world/salvage.gd").material()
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
		finish.shader = preload("res://world/cities/patina.gdshader")
		var surface := "brick" if style=="brick" else "concrete"
		finish.set_shader_parameter("stone",load("res://rendering/materials/"+surface+"_color.png"))
		finish.set_shader_parameter("grit",load("res://rendering/materials/"+surface+"_normal.png"))
		finish.set_shader_parameter("fired",style=="brick")
		mat = finish
	materials[style] = mat
	return mat


func prepare(id: String, kind: String, size: Vector3, title: String) -> void:
	slot = id
	for works in TOWNS:
		if kind in works.TYPES:
			works.new().build(self,kind,size)
			return
	match kind:
		"humvee","radar","refinery_plans":
			preload("res://world/cities/motor_pool.gd").new().build(self,kind)
		"vertibird_wreck":
			preload("res://world/airframe.gd").new().build(self)
		"canal_bed","canal_arch","canal_span":
			preload("res://world/cities/paseo.gd").new().build(self,kind)
		"capitol_dome","capitol_column","capitol_wing","ut_tower":
			preload("res://world/cities/capitol.gd").new().build(self,kind,size)
		"mission_facade","bell_tower","cloister","tower_americas":
			preload("res://world/cities/mission.gd").new().build(self,kind,size)
		_ when kind in Works.TYPES:
			Works.new().build(self,kind,size)
		_ when kind in Landmarks.TYPES:
			Landmarks.new().build(self,kind,size)
		_ when kind in Occupation.TYPES:
			Occupation.new().build(self,kind,size)
		_:
			preload("res://world/cities/metroplex.gd").new().build(self,kind,size,title)
	if kind in ["capitol_dome","mission_facade","stockyards_arch","reunion_tower"]:
		preload("res://world/cities/frontage.gd").new().detail(self,kind)


func publish(root: Node3D, kind: String, size: Vector3) -> void:
	if kind=="humvee":
		var gear := preload("res://world/model_stock.gd")
		gear.place(root,78,Vector3(-.27,2.16,-.36),-.28,.82,152.)
		gear.place(root,71,Vector3(.12,1.55,-1.88),.04,.74,96.)
	if humanoid:
		root.set_meta("profile",SkeletonProfileHumanoid.new())
	const Banner = preload("res://world/cities/river_standard.gd")
	if kind=="canal_bed":
		preload("res://world/cities/paseo.gd").water(root)
		Banner.post(root,slot)
	elif kind=="mission_facade":
		for side in [-1,1]:
			Banner.hang(root,Vector3(2.93*side,9.816,5.93),0.,1.39,5.69,2+side)
	elif kind=="bell_tower":
		Banner.hang(root,Vector3(-.39,13.81,3.73),0.,3.24,7.65,4)
	for spec in labels:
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
	for spec in boxes:
		var hit := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = spec[1]
		hit.position = spec[0]
		if spec.size()>2:
			hit.basis = spec[2]
		hit.shape = shape
		root.get_parent().add_child(hit)
	for style in batches:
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


func block(size: Vector3, tone: String, style := "stone") -> void:
	place(style,Vector3.UP*(size.y*.5-1),size+Vector3.UP*2,tone)
	for y in [size.y-.6,size.y]:
		place("stone",Vector3.UP*y,size*Vector3(1,0,1)+Vector3(.65,.32,.65),tone)
