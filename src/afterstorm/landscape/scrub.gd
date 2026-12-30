extends RefCounted

# Stock, leases, rail beds and the shed thresholds remain accessible. The
# native clumps collect at the lips of the apron and in sheltered pockets.
const UP := Vector3.UP
const GOLD := Color("c7a869")
const RUSH := Color("9c834d")
const SAGE := Color("717751")
const OLD := Color("867557")
const FLAX := Color("e2be81")
var random := RandomNumberGenerator.new()
var blocked := {}
var soft := ShaderMaterial.new()
var solid := ShaderMaterial.new()
var footprints := PackedVector3Array()
var last := Vector3.INF
var mark := 0
var blade_index := 0
var tufts: Array[Transform3D] = []
var spear: Array[Transform3D] = []
var brush: Array[Transform3D] = []
var rocks: Array[Transform3D] = []


func build(host: Node3D, game, yard: Dictionary, stems: PackedVector3Array) -> void:
	random.seed = 426048
	soft.shader = preload("scrub.gdshader")
	solid.shader = preload("shingle.gdshader")
	footprints.resize(6)
	var terrain := FastNoiseLite.new()
	terrain.seed = 91
	terrain.frequency = .090
	var keep: Array = game.cover_stacks + YardMoves.keep_clear(game.plots.plan)
	for row in keep:
		var size := Vector2(2., 3.5) if row[2] else Vector2(3.5, 2.)
		var spot := Vector2(row[0], row[1])
		var low := Vector2i((spot-size).floor())
		var high := Vector2i((spot+size).ceil())
		for x in range(low.x,high.x+1):
			for y in range(low.y,high.y+1):
				blocked[Vector2i(x,y)] = true
	for route in yard.routes.values():
		for i in route.size() - 1:
			reserve(Vector2(route[i][0], route[i][1]), Vector2(route[i+1][0], route[i+1][1]))
	for stem in stems:
		reserve(Vector2(stem.x, stem.z) * 7.8, Vector2(stem.x, stem.z) * 21.)
	for i in 3300:
		var spot := Vector2(random.randf_range(-61., 61.), random.randf_range(-46., 57.))
		if blocked.has(Vector2i(spot.floor())) or spot.length() < 11.6:
			continue
		if spot.y < -8.5 and spot.y > -34. and absf(spot.x) < 28.:
			continue
		if spot.distance_to(Vector2(9., 14.)) < 6.6:
			continue
		var coverage := terrain.get_noise_2dv(spot)
		if coverage < random.randf_range(-.13, .47):
			continue
		var scale := random.randf_range(.61, 1.31)
		if random.randf() < .22:
			spear.append(scatter(spot, scale * 1.38))
		elif random.randf() < .35:
			brush.append(scatter(spot, scale))
		else:
			tufts.append(scatter(spot, scale))
			if coverage > .36:
				tufts.append(scatter(spot + Vector2.from_angle(random.randf()*TAU)*.4, scale * .72))
		if tufts.size() + spear.size() + brush.size() >= 485:
			break
	apron(stems)
	batch(host, "Needlegrass", tufts, plume(), soft)
	batch(host, "Soapweed", spear, yucca(), soft)
	batch(host, "Sagebrush", brush, sage(), soft)
	batch(host, "Spall", rocks, stone(), solid)
	blocked.clear()


func reserve(a: Vector2, b: Vector2) -> void:
	var segments := ceili(a.distance_to(b))
	for i in segments:
		var key := Vector2i(a.lerp(b, i / float(segments)).floor())
		for x in range(-1, 2):
			for z in range(-1, 2):
				blocked[key + Vector2i(x, z)] = true


func apron(stems: PackedVector3Array) -> void:
	for axis in stems:
		var side := axis.cross(UP)
		for i in 31:
			var edge := random.randf_range(.96, 1.35) * (-1. if i % 2 else 1.)
			var pos := axis * random.randf_range(8., 17.) + side * edge
			var at := Vector2(pos.x, pos.z)
			rocks.append(scatter(at, random.randf_range(.025, .122), .007))
			if i % 6 == 0 and absf(edge) > 1.14:
				tufts.append(scatter(at, random.randf_range(.29, .78)))
	# Bunches in frost cracks along the rim. Keep them out of the rail gauge.
	for i in 57:
		var dir := Vector2.from_angle(TAU * random.randf())
		var pos := dir * random.randf_range(8.19, 11.36)
		var open := true
		for axis in stems:
			if Vector2(axis.x, axis.z).dot(dir) > .989:
				open = false
				break
		if not open:
			continue
		for n in random.randi_range(1,4):
			var point := pos + dir.orthogonal() * random.randf_range(-.24, .24)
			tufts.append(scatter(point, random.randf_range(.15, .61)))
		for n in random.randi_range(8, 23):
			rocks.append(scatter(pos + Vector2(random.randfn(.0,.34), random.randfn(.0,.31)), random.randf_range(.015,.091), .002))


func scatter(at: Vector2, scale: float, base := -.007) -> Transform3D:
	var rot := Basis(UP, random.randf() * TAU)
	var variation := Vector3(1., random.randf_range(.71,1.27), random.randf_range(.8,1.21))
	# Even a centimetre-sized fragment must have its lower face buried.
	return Transform3D(rot.scaled(variation * scale), Vector3(at.x, minf(base, scale * .024), at.y))


func batch(host: Node3D, id: String, spots: Array[Transform3D], mesh: Mesh, material: Material) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = spots.size()
	for i in spots.size():
		multi.set_instance_transform(i, spots[i])
	var view := MultiMeshInstance3D.new()
	view.name = id
	view.multimesh = multi
	view.material_override = material
	view.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.extra_cull_margin = .84
	host.add_child(view)
	spots.clear()


func blade(tool: SurfaceTool, base: Vector3, axis: Vector3, width: float, reach: float, height: float, color: Color) -> void:
	var side := axis.cross(UP) * width
	var mid := base + axis * (.31 * reach) + UP * (height * .68)
	var tip := base + axis * reach + UP * height
	var count := blade_index
	blade_index += 5
	tool.set_normal((UP + axis * .61).normalized())
	tool.set_uv(Vector2(.0,.0))
	tool.set_color(color.darkened(.52))
	tool.add_vertex(base - side)
	tool.add_vertex(base + side)
	tool.set_uv(Vector2(.0,.61))
	tool.set_color(color)
	tool.add_vertex(mid + side * .73)
	tool.add_vertex(mid - side * .73)
	tool.set_color(color.lightened(.063))
	tool.set_uv(Vector2(.0,1.))
	tool.add_vertex(tip)
	for n in [0,1,2,0,2,3,3,2,4]:
		tool.add_index(count + n)


func way() -> Vector3:
	var a := TAU * random.randf()
	return Vector3(cos(a), 0., sin(a))


func plume() -> Mesh:
	blade_index = 0
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 22:
		var axis := way()
		var h := random.randf_range(.16, .44)
		var color := RUSH.lerp(GOLD, random.randf())
		blade(tool, axis * random.randf_range(.0,.051), axis, random.randf_range(.006,.013), random.randf_range(.094,.31), h, color)
	for i in 6:
		var axis := way()
		var h := random.randf_range(.48,.72)
		blade(tool, Vector3.ZERO, axis, .005, .13, h, RUSH)
		blade(tool, axis * .096 + UP * (h * .87), axis, .012, .064, .13, FLAX)
	return tool.commit()


func yucca() -> Mesh:
	blade_index = 0
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 16:
		var axis := way()
		var reach := random.randf_range(.12, .53)
		var color := SAGE.lerp(OLD, random.randf())
		blade(tool, axis * .035, axis, .031, reach, .68 - reach, color)
	return tool.commit()


func sage() -> Mesh:
	blade_index = 0
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var axis := way()
		var h := random.randf_range(.31, .64)
		var reach := random.randf_range(.06,.36)
		blade(tool, Vector3.ZERO, axis, .011, reach, h, OLD)
		for j in 4:
			var branch := way()
			var at := axis * reach * .77 + UP * (.89 * h) + branch * .037
			blade(tool, at, branch, .032, .125, .122, SAGE.lerp(OLD,.41))
	return tool.commit()


func stone() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	# A fractured bit of limestone has a broad chipped face and a buried
	# skirt. Repeating a pointed cone leaves dark spikes along the rails.
	var toe := [Vector3(.48,-.11,.06), Vector3(.22,-.09,.43), Vector3(-.26,-.11,.38),
		Vector3(-.56,-.10,-.09), Vector3(-.11,-.11,-.39), Vector3(.38,-.10,-.31)]
	var edge := [Vector3(.36,.16,.04), Vector3(.18,.21,.26), Vector3(-.18,.19,.20),
		Vector3(-.36,.13,.01), Vector3(-.04,.21,-.23), Vector3(.23,.19,-.16)]
	var chip := Vector3(.074, .238, -.041)
	for i in 6:
		var j := (i + 1) % 6
		for vertex in [toe[i], toe[j], edge[j], toe[i], edge[j], edge[i], edge[i], edge[j], chip]:
			tool.add_vertex(vertex)
	tool.generate_normals()
	return tool.commit()


func update(player: Vector3, wind: Vector3, drift: Vector2, wet: float, dt: float) -> void:
	# The nearest stems stay flattened after a foot has passed them.
	for i in footprints.size():
		footprints[i].z = maxf(.0, footprints[i].z - dt * .33)
	if player.distance_squared_to(last) > .16 and player.y < .31:
		footprints[mark] = Vector3(player.x, player.z, 1.)
		mark = (mark + 1) % footprints.size()
		last = player
	soft.set_shader_parameter("wind", wind)
	soft.set_shader_parameter("travel", drift)
	soft.set_shader_parameter("pressed", footprints)
	soft.set_shader_parameter("foot", player)
	soft.set_shader_parameter("wet", wet)
	solid.set_shader_parameter("wet", wet)
