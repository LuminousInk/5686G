extends Node3D

const Highway = preload("res://world/highway.gd")
const Ground = preload("res://world/caliche.gd")
var atlas := preload("res://world/texas_map.gd").new()
var game
var relief
var plan: Dictionary
var roads := []
var terrain
var scenery
var chunks := {}
var cell := 999
var last_tile_check := Vector3.INF
var daylight: Sky3D
var edges := StaticBody3D.new()
var station := "temple"
var active := false


func _ready() -> void:
	game = get_parent()
	plan = game.data("zones/i35_corridor")
	relief = preload("res://world/relief.gd").new(plan)
	position = -relief.depot
	for id in ["i35","sh130","access","rail_south","rail_north"]:
		var road = preload("res://world/railway.gd").new() if id.begins_with("rail") else Highway.new()
		if id=="rail_north":
			road.tracks = 2
		road.name = id
		road.build(plan[id],16 if id=="i35" else 10,relief)
		add_child(road)
		roads.append(road)
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	layer.add_child(atlas)
	atlas.setup(self)
	# End the playable strip beyond the Dallas turnaround and the San Antonio approach.
	add_child(edges)
	var half_width := float(plan.width)*.5
	var length := float(plan.length)
	for side in [-1,1]:
		boundary(Vector3(half_width*side,0,-length*.5),Vector3(1,160,length+960))
	for z in [399,-length-190]:
		boundary(Vector3(0,0,z),Vector3(plan.width,160,1))


func boundary(center: Vector3, size: Vector3) -> void:
	var wall := CollisionShape3D.new()
	wall.shape = BoxShape3D.new()
	wall.shape.size = size
	wall.position = center
	edges.add_child(wall)


func activate() -> void:
	active = true
	terrain = Ground.new()
	terrain.setup(roads,relief)
	terrain.set_as_top_level(true)
	add_child(terrain)
	terrain.set_camera(get_viewport().get_camera_3d())
	scenery = preload("res://world/landmarks.gd").new(self)


func sky_outside(outside: bool) -> void:
	var zone = game.get_parent()
	if outside and not daylight:
		zone.get_node("Sky").environment = null
		zone.get_node("Sun").hide()
		daylight = Sky3D.new()
		add_child(daylight)
		daylight.tod.latitude = deg_to_rad(30.3)
		daylight.tod.longitude = deg_to_rad(-97.7)
		daylight.tod.utc = -6.0
		daylight.current_time = 15.6
		daylight.sun_energy = 5.8
		daylight.ambient_energy = 1.45
		daylight.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		daylight.environment.ambient_light_color = Color("ffdeb0")
		daylight.environment.ambient_light_sky_contribution = .33
		daylight.environment.fog_light_color = Color("edd8b7")
		daylight.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
		daylight.environment.volumetric_fog_enabled = true
		daylight.environment.volumetric_fog_density = .00032
		daylight.environment.fog_enabled = true
		daylight.environment.fog_density = .00115
	elif not outside and daylight:
		remove_child(daylight)
		daylight.queue_free()
		daylight = null
		zone.get_node("Sky").environment = zone.lighting.env
		zone.get_node("Sun").show()


func refresh(at: Vector3) -> void:
	if not active:
		if absf(at.x)<42 and absf(at.z)<48:
			return
		activate()
	var distance := Vector2(at.x,at.z).length()
	sky_outside(distance>165)
	if distance<32 and not game.car.driving and game.car.position.length()<42:
		shutdown()
		return
	var north := position.z-at.z
	var index := clampi(floori(north/plan.chunk),-1,28)
	if at.distance_to(last_tile_check)>120:
		last_tile_check = at
		terrain.stream(at)
	terrain.set_camera(get_viewport().get_camera_3d())
	if cell==index:
		return
	cell = index
	for key in chunks.keys():
		if absi(key-cell)>2:
			chunks[key].queue_free()
			chunks.erase(key)
	for k in range(maxi(-1,cell-2),mini(29,cell+3)):
		if chunks.has(k):
			continue
		var part := Node3D.new()
		part.name = "Mile_%d" % (k+1)
		add_child(part)
		chunks[k] = part
		for road in roads:
			road.section(part,k,plan.chunk)
		if k==floori((position.z-35)/plan.chunk):
			var gate := Node3D.new()
			gate.position = Vector3(68,0,35)-position
			gate.rotation.y = -PI/2
			part.add_child(gate)
			scenery.sign_at(gate,Vector3.ZERO,"I-35   /   DALLAS   ·   SAN ANTONIO")
		if k>=0:
			scenery.scatter(part,k,plan.chunk)
		for entry in plan.stations:
			if entry.type!="depot" and floori(entry.north/plan.chunk)==k:
				scenery.build(part,entry)
	for entry in plan.stations:
		if absf(north-entry.north)<plan.chunk and station!=entry.id:
			station = entry.id
			game.notify(entry.name)


func shutdown() -> void:
	for part in chunks.values():
		part.queue_free()
	chunks.clear()
	terrain.queue_free()
	terrain = null
	scenery = null
	last_tile_check = Vector3.INF
	cell = 999
	active = false


func _physics_process(_delta: float) -> void:
	refresh(game.car.position if game.car.driving else game.player.position)
