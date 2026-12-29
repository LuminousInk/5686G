extends RefCounted

var zone
var roads: Array
var terrain
var rng := RandomNumberGenerator.new()
var rejected := 0
var planted := 0
var forecourts := {}
var approaches := preload("res://world/north/approaches.gd").new()


func _init(owner) -> void:
	zone = owner
	roads = zone.roads
	terrain = zone.terrain
	for site in zone.stops:
		var bin := floori(site.z/128.)
		for i in range(bin-1,bin+2):
			if not forecourts.has(i):
				forecourts[i] = []
			forecourts[i].append(Vector2(site.x,site.z))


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


static func pools(root: Node3D, point: Vector3, basins: Array, channel: Callable) -> void:
	# Horizontal water intersects the sloped basin, leaving the rest of the bed dry.
	var river := SurfaceTool.new()
	river.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pool in basins:
		var center: float = point.x+pool.x
		var level: float = point.y
		for dx in range(-int(pool.y)-10,int(pool.y)+10,4):
			var x := center+dx
			var start := Vector3(x,level,channel.call(x,point))
			var end := Vector3(x+4,level,channel.call(x+4,point))
			var width := Vector3.BACK*(33 if point.z < -6000 else 22)
			for v in [start-width,start+width,end-width,end-width,start+width,end+width]:
				river.add_vertex(v)
	river.generate_normals()
	var water := MeshInstance3D.new()
	water.name = "RemnantPools"
	water.mesh = river.commit()
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://world/river.gdshader")
	surface.set_shader_parameter("ripples",preload("res://rendering/materials/soil_normal.png"))
	water.material_override = surface
	root.add_child(water)


func crossing(root: Node3D, point: Vector3) -> void:
	pools(root,point+Vector3.UP*zone.relief.WATER_Y,zone.relief.pools(point),zone.relief.channel)
	box(root,point+Vector3.DOWN*.46,Vector3(15.9,.86,142),"69635b")
	preload("res://world/garden.gd").occlude(root,point+Vector3.DOWN*.46,Vector3(15,.6,140))
	for side in [-1,1]:
		var edge: Vector3 = point+Vector3.RIGHT*side*6.3
		box(root,edge+Vector3.UP*.49,Vector3(.52,1,140),"c9bba4",true)
		for z in range(-60,61,20):
			box(root,edge+Vector3(0,1,z),Vector3(.52,12,.52),"833c23")
			box(root,edge+Vector3(0,6.65,z),Vector3(.46,.48,20),"88462d")
			var post := Node3D.new()
			post.position = edge+Vector3(0,3.85,z+5)
			post.rotation.x = .98
			root.add_child(post)
			box(post,Vector3.ZERO,Vector3(.32,.32,11.86),"984a2d")
	for z in range(-60,61,20):
		box(root,point+Vector3(0,6.8,z),Vector3(13,.46,.44),"6c3828")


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
	if entry.type in ["bridge","scrapyard"]:
		crossing(root,p)
	if entry.type=="bridge":
		sign_at(root,roads[0].at_north(-roads[1].samples[0].z-100),"I-35   ↖      SH 130   ↗")


func reserved(point: Vector3, margin: float) -> bool:
	for stop in forecourts.get(floori(point.z/128.),[]):
		if Vector2(point.x,point.z).distance_squared_to(stop)<pow(19+margin,2):
			return true
	var at := Vector2(point.x+zone.position.x,point.z+zone.position.z)
	if zone.relief.antone and at.y>6700. and zone.relief.Antone.reserved(at):
		return true
	for site in zone.plan.sectors:
		# Small salvage beacons use surveyed clearings. Reserving a whole
		# hub would clear the roadside and reroll neighboring tree stands.
		if site.id in approaches.CLEARINGS:
			continue
		var radius := 205.0 if site.id in ["nukees","cota","wattz","dealey","poseidon"] else 97.0
		if at.distance_squared_to(Vector2(site.xz[0],site.xz[1]))<pow(radius+margin,2):
			return true
	return false


func excluded(point: Vector3, margin := 0.0) -> bool:
	if reserved(point,margin):
		return true
	point.y = 0
	if zone.game.town and zone.game.town.covers(point+zone.position,maxf(1.5,margin)):
		return true
	for road in roads:
		if not road.nearby(point,maxf(5,margin)):
			continue
		if road.mask.is_point_inside(point,Transform3D.IDENTITY):
			return true
		if margin>0 and road.curve.get_closest_point(point).distance_to(point)<road.half+margin:
			return true
	return false


func scatter(root: Node3D, cell: int, span: float) -> void:
	preload("res://world/escarpments.gd").new().build(self,root,cell,span)
	preload("res://world/woodland.gd").new().build(self,root,cell,span)
	approaches.dress(root,cell,zone)
	rng.seed = 50000+cell

