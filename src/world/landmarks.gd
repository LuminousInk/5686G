extends RefCounted

const Service = preload("res://world/service_stop.gd")

var zone
var roads: Array
var terrain
var rng := RandomNumberGenerator.new()
var rejected := 0
var planted := 0


func _init(owner) -> void:
	zone = owner
	roads = zone.roads
	terrain = zone.terrain


func box(root: Node3D, at: Vector3, size: Vector3, tint: String, solid := false) -> void:
	var item: Dictionary = zone.resolver.spec("prop.roadside_"+tint,size,Color(tint),"Roadside")
	item.ls_tag = "LS-6858FE3896"
	if tint in ["275a49","594639","776957"]:
		item.ls_tag = "LS-D138D52371"
	elif tint in ["984932","856d5e","413b36"]:
		item.ls_tag = "LS-B1F64CF85C"
	if not solid:
		item.collision = "none"
	var body: Node3D = zone.resolver.create(item)
	body.position = at-Vector3.UP*size.y*.5
	root.add_child(body)


func sign_at(root: Node3D, point: Vector3, text: String) -> void:
	var panel := point+Vector3.UP*6.7
	box(root,panel,Vector3(10,2.2,.22),"275a49")
	for side in [-1,1]:
		box(root,point+Vector3(8.8*side,3.5,0),Vector3(.21,7,.21),"594639")
	box(root,panel-Vector3.BACK*.22,Vector3(18,.26,.2),"776957")
	var label := Label3D.new()
	label.text = text
	label.font_size = 72
	label.pixel_size = .009
	label.outline_size = 4
	label.position = panel+Vector3.BACK*.14
	root.add_child(label)


func crossing(root: Node3D, point: Vector3) -> void:
	# Horizontal water intersects the sloped basin, leaving the rest of the bed dry.
	var river := SurfaceTool.new()
	river.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pool in zone.relief.pools(point):
		var center: float = point.x+pool.x
		var level: float = point.y+zone.relief.WATER_Y
		for dx in range(-int(pool.y)-10,int(pool.y)+10,4):
			var x := center+dx
			var start := Vector3(x,level,zone.relief.channel(x,point))
			var end := Vector3(x+4,level,zone.relief.channel(x+4,point))
			var width := Vector3.BACK*32
			for v in [start-width,start+width,end-width,end-width,start+width,end+width]:
				river.add_vertex(v)
	river.generate_normals()
	var water := MeshInstance3D.new()
	water.name = "RemnantPools"
	water.mesh = river.commit()
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://world/river.gdshader")
	var waves := NoiseTexture2D.new()
	waves.seamless = true
	waves.as_normal_map = true
	waves.noise = FastNoiseLite.new()
	surface.set_shader_parameter("ripples",waves)
	water.material_override = surface
	root.add_child(water)
	preload("res://world/waterline.gd").new().build(self,root,point)
	box(root,point+Vector3.DOWN*.46,Vector3(15.9,.86,142),"69635b")
	preload("res://world/garden.gd").occlude(root,point+Vector3.DOWN*.46,Vector3(15,.6,140))
	for side in [-1,1]:
		var footing := Node3D.new()
		footing.position = point+Vector3(0,-2.15,side*69.)
		footing.rotation.x = side*.22
		root.add_child(footing)
		box(footing,Vector3.ZERO,Vector3(16,3.3,6),"756f67")
		for station in range(-48,49,24):
			var pier := point+Vector3(4.8*side,0,station)
			var depth: float = maxf(2.,pier.y-zone.relief.grade(pier.x,pier.z)+2.)
			box(root,pier-Vector3.UP*depth*.5,Vector3(1.7,depth,2.6),"77746b",true)
		var edge: Vector3 = point+Vector3.RIGHT*side*7.65
		box(root,edge+Vector3.UP*.49,Vector3(.52,1,140),"c9bba4",true)
	preload("res://world/tied_truss.gd").new().build(root,point,zone.relief.crossings.find(point))
	if point==zone.relief.crossings[2]:
		preload("res://world/landing.gd").new().build(root,point,zone.relief)


func build(root: Node3D, entry: Dictionary) -> void:
	var p: Vector3 = roads[0].at_north(entry.north)
	if entry.type=="terminus":
		var marker := Node3D.new()
		marker.position = roads[0].at_north(90)
		marker.rotation.y = PI
		root.add_child(marker)
		sign_at(marker,Vector3.ZERO,"I-35 S   /   SAN ANTONE")
	else:
		sign_at(root,roads[0].at_north(entry.north-98),"I-35 N    •    "+entry.name.split("   /")[0].to_upper())
	if entry.type in ["bridge","scrapyard","river"]:
		var slot := 2 if entry.type=="river" else (1 if entry.type=="scrapyard" else 0)
		crossing(root,zone.relief.crossings[slot])
	if entry.type=="bridge":
		sign_at(root,roads[0].at_north(-roads[1].samples[0].z-100),"I-35   ↖      SH 130   ↗")


func reserved(point: Vector3, margin: float) -> bool:
	var at := Vector2(point.x+zone.position.x,point.z+zone.position.z)
	if preload("res://world/rangers/range.gd").reserve(at,margin):
		return true
	if Service.PAD.grow(margin).has_point(at):
		return true
	for site in zone.plan.sectors:
		if preload("res://world/rangers/range.gd").sites.has(site.id):
			continue
		var radius := 205.0 if site.id in ["nukees","cota","wattz","dealey","poseidon"] else 97.0
		if at.distance_squared_to(Vector2(site.xz[0],site.xz[1]))<pow(radius+margin,2):
			return true
	return false


func excluded(point: Vector3, margin := 0.0) -> bool:
	if reserved(point,margin):
		return true
	point.y = 0
	for road in roads:
		if not road.nearby(point,maxf(5,margin)):
			continue
		if road.mask.is_point_inside(point,Transform3D.IDENTITY):
			return true
		if margin>0 and road.curve.get_closest_point(point).distance_to(point)<road.half+margin:
			return true
	return false


func scatter(root: Node3D, cell: int, span: float) -> void:
	if cell==floori((zone.position.z-Service.ORIGIN.z)/span):
		Service.new().build(root,zone.relief)
	preload("res://world/escarpments.gd").new().build(self,root,cell,span)
	preload("res://world/woodland.gd").new().build(self,root,cell,span)
	rng.seed = 50000+cell
