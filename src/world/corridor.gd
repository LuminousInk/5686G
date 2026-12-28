extends Node3D

const Highway = preload("res://world/highway.gd")
const Ground = preload("res://world/caliche.gd")
var atlas := preload("res://world/texas_map.gd").new()
var encounters := preload("res://world/encounter_director.gd").new()
var resolver
var director := preload("res://world/biome_director.gd").new()
var population := preload("res://world/population/population.gd").new()
var cities := preload("res://world/cities/districts.gd").new()
var sectors := preload("res://world/corridor_streamer.gd").new()
var game
var relief
var plan: Dictionary
var roads := []
var terrain
var south := preload("res://world/san_antone.gd").new()
var signage := preload("res://world/site_details.gd").new()
var scenery
var uplands
var chunks := {}
var cell := 999
var last_tile_check := Vector3.INF
var daylight: WorldEnvironment
var horizon: CameraAttributesPractical
var edges := StaticBody3D.new()
var station := "temple"
var active := false


func _ready() -> void:
	game = get_parent()
	preload("res://world/model_stock.gd").ready()
	preload("res://world/population/cast.gd").ready()
	plan = game.data("zones/i35_corridor")
	relief = preload("res://world/relief.gd").new(plan)
	position = -relief.depot
	resolver = preload("res://world/asset_tag_resolver.gd").new(game.data("assets/archive_manifest"))
	plan.sectors = game.data("zones/sector_index").sectors
	preload("res://world/rangers/range.gd").setup(plan.sectors)
	add_child(sectors)
	sectors.setup(self)
	sectors.instantiated.connect(preload("res://world/garden.gd").interior.bind(game))
	sectors.instantiated.connect(game.saves.apply_delta)
	sectors.sector_started.connect(game.saves.restore_drops)
	preload("res://world/paluxy.gd").bind_site(self)
	add_child(director)
	director.setup(self)
	for id in ["i35","sh130","access","rail_south","rail_north","nw","chalk","se","sw"]:
		var road = preload("res://world/railway.gd").new() if id.begins_with("rail") else Highway.new()
		if id=="rail_north":
			road.tracks = 2
		road.name = id
		road.build(plan[id],16 if id=="i35" else 10,relief)
		add_child(road)
		roads.append(road)
	preload("res://world/yard_bluffs.gd").new().build(self)
	add_child(cities)
	cities.setup(self)
	add_child(population)
	population.setup(self)
	game.progress.corridor_seed = randi() & 0x7fffffff
	add_child(encounters)
	encounters.setup(self)
	south.setup(self)
	sectors.sector_started.connect(signage.build.bind(self))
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
		boundary(Vector3(half_width*side+40,0,-length*.5),Vector3(1,480,length+960))
	for z in [399,-length-190]:
		boundary(Vector3(40,0,z),Vector3(plan.width,480,1))


func boundary(center: Vector3, size: Vector3) -> void:
	var wall := CollisionShape3D.new()
	wall.shape = BoxShape3D.new()
	wall.shape.size = size
	wall.position = center
	edges.add_child(wall)


func activate() -> void:
	active = true
	terrain = Ground.new()
	terrain.setup(relief)
	terrain.set_as_top_level(true)
	add_child(terrain)
	terrain.set_camera(get_viewport().get_camera_3d())
	scenery = preload("res://world/landmarks.gd").new(self)
	uplands = preload("res://world/backcountry.gd").new()
	add_child(uplands)
	uplands.setup(self)


# Keep the physical rig's adaptation limits while focusing to the horizon.
# Godot uses EV100 on the physical lens and ISO on the practical lens.
func distant_focus(rig: CameraAttributesPhysical) -> CameraAttributesPractical:
	if not horizon:
		horizon = CameraAttributesPractical.new()
	horizon.exposure_sensitivity = rig.exposure_sensitivity
	horizon.exposure_multiplier = rig.exposure_multiplier
	horizon.auto_exposure_min_sensitivity = 100.*pow(2.,rig.auto_exposure_min_exposure_value)
	horizon.auto_exposure_max_sensitivity = 100.*pow(2.,rig.auto_exposure_max_exposure_value)
	horizon.auto_exposure_speed = rig.auto_exposure_speed
	horizon.auto_exposure_scale = rig.auto_exposure_scale
	horizon.auto_exposure_enabled = rig.auto_exposure_enabled
	return horizon


func sky_outside(outside: bool,far_field := true) -> void:
	var zone = game.get_parent()
	var sky: WorldEnvironment = zone.get_node("Sky")
	var distant := outside and far_field
	if distant and (not horizon or sky.camera_attributes!=horizon):
		sky.camera_attributes = distant_focus(zone.lighting.exposure)
	elif not distant and horizon and sky.camera_attributes==horizon:
		sky.camera_attributes = zone.lighting.exposure
	if outside == (daylight != null):
		return
	daylight = sky if outside else null
	sky.environment = zone.lighting.env.duplicate() if outside else zone.lighting.env
	# Keep the panorama sun the same size. Over a long outdoor shadow
	# cascade, use filtered shadows to keep thin poles and fences readable.
	zone.lighting.sun.light_angular_distance = .025 if outside else .55
	zone.lighting.sun.directional_shadow_max_distance = 290 if outside else 64
	zone.lighting.sun.light_color = Color("ffe2bf" if outside else "ffcf8c")
	zone.lighting.sun.light_energy = 3.98 if outside else 7.
	zone.lighting.sun.shadow_bias = .045 if outside else .1
	zone.lighting.sun.shadow_normal_bias = .92 if outside else 2.
	zone.lighting.sun.light_volumetric_fog_energy = .41 if outside else 1.4
	zone.garden.apply_environment(sky.environment)
	if outside:
		sky.environment.sky = Sky.new()
		var clouds := ShaderMaterial.new()
		clouds.shader = preload("res://world/high_plains.gdshader")
		clouds.set_shader_parameter("fallout",0.)
		clouds.set_shader_parameter("weather_map",preload("res://world/sky/sunflowers_puresky_2k.hdr"))
		sky.environment.sky.process_mode = Sky.PROCESS_MODE_REALTIME
		sky.environment.sky.sky_material = clouds
		sky.environment.fog_aerial_perspective = .85
		sky.environment.ambient_light_energy = .30
		sky.environment.adjustment_contrast = 1.165
		sky.environment.tonemap_exposure = .78
		sky.environment.glow_intensity = .063
		sky.environment.volumetric_fog_sky_affect = .11
		sky.environment.volumetric_fog_length = 122
		sky.environment.fog_density = .00055
		sky.environment.fog_light_energy = .71
		sky.environment.fog_sun_scatter = .13


func refresh(at: Vector3,observer := false) -> void:
	sectors.request(at)
	cities.request(at)
	if not active:
		if not observer and absf(at.x)<42 and absf(at.z)<48:
			return
		activate()
	var distance := Vector2(at.x,at.z).length()
	sky_outside(observer or distance>165,distance>165)
	if not observer and distance<32 and not game.car.driving and game.car.position.length()<42:
		shutdown()
		return
	var north := position.z-at.z
	var index := clampi(floori(north/plan.chunk),-1,28)
	if at.distance_to(last_tile_check)>120:
		last_tile_check = at
		terrain.stream(at)
	terrain.set_camera(get_viewport().get_camera_3d())
	uplands.request(at)
	population.stream(at,observer)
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
			scenery.sign_at(gate,Vector3.ZERO,"I-35   /   DALLAS   ·   SAN ANTONE")
		if k>=0:
			scenery.scatter(part,k,plan.chunk)
		for entry in plan.stations:
			if entry.type!="depot" and floori(entry.north/plan.chunk)==k:
				scenery.build(part,entry)
	if observer:
		return
	for entry in plan.stations:
		if absf(north-entry.north)<plan.chunk and station!=entry.id:
			station = entry.id
			game.notify(entry.name)


func shutdown() -> void:
	population.close()
	for part in chunks.values():
		part.queue_free()
	chunks.clear()
	uplands.queue_free()
	uplands = null
	terrain.queue_free()
	terrain = null
	scenery = null
	last_tile_check = Vector3.INF
	cell = 999
	active = false


func _physics_process(_delta: float) -> void:
	var at: Vector3 = game.car.position if game.car.driving else game.player.position
	# Park the singleton before its collision tile streams away.
	var distant: bool = not game.car.driving and game.car.position.distance_to(at)>600
	if distant!=game.car.freeze:
		game.car.freeze = distant
	refresh(at)
	director.update(at,_delta)
	if active:
		population.advance(_delta,at)
		encounters.update(at,_delta)
		south.update(_delta)
		if game.car.driving:
			discover(at)
		else:
			discover_holding(at)


func discover_holding(at: Vector3) -> void:
	if at.z<2200. or at.z>4550.:
		return
	for info: Dictionary in preload("res://world/rangers/range.gd").sites.values():
		if info.id in game.progress.beacons:
			continue
		if Vector2(at.x,at.z).distance_squared_to(info.center)<pow(info.radius+8.,2):
			game.progress.beacons.append(info.id)
			game.notify("Discovered   ·   "+info.title)
			return


func discover(at: Vector3) -> void:
	for entry in plan.sectors:
		var distance := 85. if preload("res://world/rangers/range.gd").sites.has(entry.id) else 250.
		if not entry.id in game.progress.beacons and Vector2(at.x,at.z).distance_to(Vector2(entry.xz[0],entry.xz[1]))<=distance:
			game.progress.beacons.append(entry.id)
			game.notify("Discovered   ·   "+entry.title)


func travel(id: String) -> bool:
	if not id in game.progress.beacons or not sectors.catalog.has(id) or game.hp<=0 or game.yard.defense.active:
		return false
	var row: Dictionary = sectors.catalog[id]
	var spawn: Vector3 = sectors.location(id,row.vehicle_spawn)
	if sectors.loaded.has(id):
		spawn = sectors.loaded[id].get_node("VehicleSpawn").global_position
	refresh(spawn)
	game.car.freeze = false
	game.car.drive(Vector2.ZERO)
	game.car.linear_velocity = Vector3.ZERO
	game.car.angular_velocity = Vector3.ZERO
	game.car.rotation = Vector3.ZERO
	game.car.position = spawn
	game.car.sleeping = false
	game.player.velocity = Vector3.ZERO
	game.player.position = spawn if game.car.driving else sectors.location(id,[row.vehicle_spawn[0]+3,.5,row.vehicle_spawn[2]])
	game.notify(row.title)
	return true
