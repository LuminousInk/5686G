class_name PlotBuild
extends RefCounted

# Sizes, paints and plain shapes for the plots, and the flag. Finished art in res://archive/plots replaces a building file by file.
const ART := "res://archive/plots/"
const TONES := {"dark":"2f2a26","steel":"7d7a73","wood":"74573b","sand":"b7a27e","clay":"94523a","red":"8a3226","green":"4d6639","glass":"bcd6cf","water":"3f8f98","glow":"ffc46a"}
const SKINS := {"wood":"","sand":"cast","clay":"brick","red":"brick","dark":"iron","steel":"iron","main":"cast","trim":"iron"}
# A medium plot: what clears the rails and cars around the turntable.
const FULL := Vector3(10,0,8)
# Two bays of the train shed, under the roof.
const SHED := Vector3(11,0,7.4)
static var paints := {}
static var flags := {}


static func size_of(plot: Dictionary) -> Vector3:
	if plot.size=="wall":
		return Vector3(PlotWall.span(plot),0,2.4)
	if plot.size=="power":
		return Vector3(7,0,8) if plot.get("yard_layout")=="claude_long" else Vector3(8,0,9)
	if plot.size=="major":
		return SHED
	return FULL if plot.get("yard_layout")=="claude_long" else Vector3(11,0,9)


static func paint(tone: String, faction: Dictionary) -> BaseMaterial3D:
	var key: String = tone+(faction.main if tone in ["main","trim"] else "")
	if paints.has(key):
		return paints[key]
	var mat: BaseMaterial3D = ORMMaterial3D.new() if tone=="steel" else StandardMaterial3D.new()
	mat.albedo_color = Color(faction[tone]) if tone in ["main","trim"] else Color(TONES[tone])
	if mat is ORMMaterial3D:
		# Match rust to the iron relief. Read occlusion, roughness and metal
		# together so the world projection only samples one packed map.
		mat.albedo_texture = load("res://rendering/materials/%s_color.png" % SKINS[tone])
		mat.orm_texture = load("res://rendering/materials/%s_orm.png" % SKINS[tone])
	else:
		mat.roughness = .82
	if SKINS.get(tone,""):
		mat.normal_enabled = true
		mat.normal_texture = load("res://rendering/materials/%s_normal.png" % SKINS[tone])
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3.ONE*.5
	if tone=="glass":
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color.a = .32
		mat.roughness = .08
	elif tone=="water":
		mat.roughness = .06
	elif tone=="glow":
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = 2.2
	paints[key] = mat
	return mat


static func flag(id: String, faction: Dictionary) -> Texture2D:
	if not flags.has(id):
		if ResourceLoader.exists(ART+"flags/%s.png" % id):
			flags[id] = load(ART+"flags/%s.png" % id)
		else:
			var art := Image.new()
			art.load_svg_from_string(faction.emblem,1.6)
			art.generate_mipmaps()
			flags[id] = ImageTexture.create_from_image(art)
	return flags[id]


static func form(kind: String, size: Vector3) -> Mesh:
	match kind:
		"cyl","hcyl","disc":
			var tube := CylinderMesh.new()
			tube.top_radius = .5
			tube.bottom_radius = .5
			tube.height = 1
			tube.radial_segments = 20
			tube.rings = 1
			return tube
		"cone","dish":
			var cone := CylinderMesh.new()
			cone.top_radius = .06
			cone.bottom_radius = .5
			cone.height = 1
			cone.radial_segments = 20
			cone.rings = 1
			return cone
		"ball":
			var ball := SphereMesh.new()
			ball.radius = .5
			ball.height = 1
			ball.radial_segments = 24
			ball.rings = 12
			return ball
		"half":
			var vault := CylinderMesh.new()
			vault.top_radius = .5
			vault.bottom_radius = .5
			vault.height = 1
			vault.radial_segments = 24
			vault.rings = 1
			return vault
		"roof","tent":
			return PrismMesh.new()
	return BoxMesh.new()


# One row: tier, kind, x, y of the underside, z, size, turn, tone. The front of a plot faces +Z.
static func part(root: Node3D, row: Array, faction: Dictionary) -> Node3D:
	var at := Vector3(row[2],row[3],row[4])
	var size := Vector3(row[5],row[6],row[7])
	if row[1]=="can":
		var tone: String = row[9]
		var can := Visuals.mount(root,{"mesh_path":YardSet.FREIGHT % ("container_"+tone)})
		if can:
			var along := size.x>=size.z
			can.position = at
			can.scale = Vector3((size.x if along else size.z)/6.06,size.y/2.59,(size.z if along else size.x)/2.44)
			can.rotation_degrees.y = row[8]+(0.0 if along else 90.0)
			return can
		row = row.duplicate()
		row[9] = "trim"
	var node := MeshInstance3D.new()
	node.mesh = form(row[1],size)
	node.material_override = paint(row[9],faction)
	node.position = at+Vector3.UP*size.y*.5
	node.scale = size
	node.rotation_degrees.y = row[8]
	match row[1]:
		# A slab's turn is its fall towards the front.
		"slab": node.rotation_degrees = Vector3(row[8],0,0)
		"roof","tent":
			# The ridge runs along the longer side given.
			if row[8]==0:
				node.rotation_degrees.y = 90
				node.scale = Vector3(size.z,size.y,size.x)
			else:
				node.rotation_degrees.y = 0
		"half":
			node.position.y = at.y
			node.rotation_degrees = Vector3(0,0,90)
			node.scale = Vector3(size.y*2,size.x,size.z)
		"hcyl":
			node.rotation_degrees = Vector3(0,0,90)
			node.scale = Vector3(size.y,size.x,size.z)
		"disc":
			node.rotation_degrees = Vector3(90,0,0)
			node.scale = Vector3(size.x,size.z,size.y)
		"dish":
			node.rotation_degrees = Vector3(-68,row[8],0)
			node.scale = Vector3(size.x,size.y*.32,size.z)
		"lattice":
			node.mesh = lattice(size)
			node.scale = Vector3.ONE
	node.layers |= Visuals.BOUNCED
	root.add_child(node)
	return node


static func lattice(size: Vector3) -> Mesh:
	var tool := SurfaceTool.new()
	var bar := BoxMesh.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners := [Vector3(-.5,0,-.5),Vector3(.5,0,-.5),Vector3(.5,0,.5),Vector3(-.5,0,.5)]
	var steps := maxi(2,roundi(size.y/1.3))
	for i in 4:
		var a: Vector3 = corners[i]*Vector3(size.x,0,size.z)
		var b: Vector3 = corners[(i+1)%4]*Vector3(size.x,0,size.z)
		var top := Vector3.UP*size.y
		strut(tool,bar,a,a+top,.12)
		for k in steps:
			var low := top*k/steps
			var high := top*(k+1)/steps
			strut(tool,bar,a+low,b+high,.06)
			strut(tool,bar,a+high,b+high,.06)
	var mesh := tool.commit()
	var lift := SurfaceTool.new()
	lift.append_from(mesh,0,Transform3D(Basis(),Vector3.DOWN*size.y*.5))
	return lift.commit()


static func strut(tool: SurfaceTool, bar: Mesh, from: Vector3, to: Vector3, wide: float) -> void:
	var way := (to-from).normalized()
	var side := way.cross(Vector3.RIGHT if absf(way.y)>.9 else Vector3.UP).normalized()
	tool.append_from(bar,0,Transform3D(Basis(side*wide,way*from.distance_to(to),side.cross(way)*wide),(from+to)*.5))


# Returns every visible part of the tier, lowest first, for the raising animation.
static func raise(body: StaticBody3D, spec: Dictionary, faction: Dictionary, tier: int) -> Array:
	var model := Visuals.mount(body,{"mesh_path":ART+"%s_%d.glb" % [spec.id,tier]})
	if not model:
		BuildState.watch(body)
		return BuildSite.raise(body,spec,faction,tier)
	for inner in model.find_children("*","StaticBody3D",true,false):
		inner.set_meta("plot",body.get_meta("plot"))
	return [model]


# The crew's end of it: poles and planks go up round the new work, and it grows behind them instead of appearing.
static func going_up(body: StaticBody3D, parts: Array, fresh: int, time: float) -> void:
	BuildState.going_up(body,parts.filter(func(part): return int(part.get_meta("tier",fresh))==fresh),time)


# Condition 1 is sound, 0 a ruin: scorch, sheets gone, smoke from the worst of it.
static func wear(body: StaticBody3D, condition: float) -> void:
	BuildState.wear(body,condition)


# A mast at a front corner; the cloth is drawn both ways round and hangs from its top edge.
static func fly(root: Node3D, id: String, faction: Dictionary, size: Vector3, tier: int) -> void:
	# Under the shed roof it stands on the left and keeps low.
	var indoors := size.z==SHED.z
	var tall := 4.3 if indoors else 3.6+tier*.9
	var side := -1.0 if indoors else 1.0
	var foot := Vector3(side*(size.x*.5-.3),0,size.z*.5-.3)
	part(root,[1,"cyl",foot.x,0,foot.z,.09,tall,.09,0,"steel"],faction)
	part(root,[1,"box",foot.x,-.05,foot.z,.4,.2,.4,0,"sand"],faction)
	part(root,[1,"ball",foot.x,tall-.03,foot.z,.15,.15,.15,0,"trim"],faction)
	var block := CollisionShape3D.new()
	block.shape = BoxShape3D.new()
	block.shape.size = Vector3(.2,tall,.2)
	block.position = foot+Vector3.UP*tall*.5
	root.add_child(block)
	var cloth := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	var wide := 1.35 if indoors else 1.6
	sheet.size = Vector2(wide,wide*2/3)
	sheet.subdivide_width = 10
	sheet.orientation = PlaneMesh.FACE_Z
	cloth.mesh = sheet
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://gameplay/plot_flag.gdshader")
	ink.set_shader_parameter("art",flag(id,faction))
	cloth.material_override = ink
	cloth.layers |= Visuals.BOUNCED
	cloth.position = foot+Vector3(-side*(wide*.5+.05),tall-wide/3-.1,0)
	cloth.rotation_degrees.y = 180.0 if indoors else 0.0
	root.add_child(cloth)
