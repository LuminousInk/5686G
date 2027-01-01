extends "res://tests/terrain_verge_native.gd"

# The lightweight shader uses a logistic weight along each axis, then
# doubles the missing share. Invert the weight at both ends of each ramp.
# A missing neighbour on one axis is the tightest case at the outer edge.
# Two missing neighbours start the transition closest to the player.
func margin(terrain, params: Dictionary) -> bool:
	var step: float = terrain.vertex_spacing
	var tile: float = terrain.region_size*step
	var reach: float = step*(pow(2.,terrain.mesh_lods-1)+1.)
	var local: float = step*(terrain.mesh_size+4.)
	var blend: float = params.get(&"region_blend",0.)
	var power := 2.+126.*(1.-blend)
	var code: String = terrain.material.shader_override.code
	var ramp := RegEx.create_from_string("smoothstep\\(([^,]+), *([^,]+), *get_region_blend\\(")
	var taps := ramp.search_all(code)
	if taps.size()!=3:
		return fail("height and two normal samples must blend into the survey")
	var clearance := INF
	var onset := 0.
	for tap in taps:
		var low := tap.get_string(1).to_float()
		var high := tap.get_string(2).to_float()
		if low<=0. or low>=high or high>=1.:
			return fail("invalid survey transition")
		var corner := 1.-sqrt(1.-low*.5)
		var start := 1./(1.+pow(1./corner-1.,1./power))
		var end := 1./(1.+pow(2./high-1.,1./power))
		# Include the shader's 0.0011 bias in the less favourable direction.
		clearance = minf(clearance,(.4989-end)*tile)
		onset = maxf(onset,(.5011-start)*tile)
	print("TERRAIN_TILE_BLEND clearance=",clearance," required=",reach," corner onset=",onset)
	# Stream out to 800 m and recheck after 120 m of travel. Leave space
	# for a normal tap even at a corner of the full-resolution mesh.
	if onset+local+step>800.-120.:
		return fail("far survey affects near field")
	return clearance>=reach or fail("missing neighbour inside clipmap morph")


func depot_heights() -> PackedFloat32Array:
	var result := PackedFloat32Array()
	for z in range(-512,513,64):
		for x in range(-512,513,64):
			var h: float = world.terrain.data.get_height(Vector3(x,0.,z))
			if not is_finite(h):
				return PackedFloat32Array()
			result.append(h)
	return result


func stage(point: Vector3) -> void:
	game.player.position = point+Vector3.UP*.6
	game.player.velocity = Vector3.ZERO
	world.refresh(game.player.position)
	for tick in 24:
		await physics_frame


func reload_tiles() -> bool:
	var terrain = world.terrain
	var params: Dictionary = terrain.material.get("_shader_parameters")
	if not margin(terrain,params):
		return false
	var folds: Texture2D = params[&"horizon_folds"]
	var site: Vector3 = game.player.position
	var tiles: Array = terrain.tiles.keys()
	var heights := depot_heights()
	await stage(world.position+world.roads[0].at_north(4107.))
	for tile in tiles:
		if terrain.tiles.has(tile):
			return fail("depot region still resident")
	await stage(site)
	params = terrain.material.get("_shader_parameters")
	if terrain!=world.terrain or folds!=params.get(&"horizon_folds"):
		return fail("survey replaced during streaming")
	if heights.is_empty() or heights!=depot_heights():
		return fail("height drift after depot reload")
	print("TERRAIN_RELOAD_PASS regions=",tiles.size()," heights=",heights.size())
	return true


func run() -> void:
	if not await launch() or not await walk() or not check_horizon() or not await reload_tiles():
		quit(1)
		return
	quit()
