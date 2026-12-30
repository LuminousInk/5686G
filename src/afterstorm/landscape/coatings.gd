extends RefCounted

# Replace only surface instances in full play. The four-way light inspector
# still owns the underlying meshes, UV2 atlases and original materials.
const MAPS := "res://afterstorm/landscape/maps/"
const IRON := "rusty_metal_04"
const SLAB := "concrete_floor_damaged_01"
const SOIL := "dry_ground_rocks"
const PAPER := preload("res://world/materials/wash.png")
const PARTS := ["DepotYard", "TurntableOil", "RoundhouseBays", "Roof", "Rails", "Sidings",
	"Shed9", "Rocks", "Services", "RollingStock", "BoilerValves"]
const PAINT := ["Enamel", "Oxide", "Ivory", "Canary", "Turquoise", "Tank", "Door"]
const STAIN := {
	"Truss": Vector3(.40,.46,.51), "Iron": Vector3(.32,.39,.48), "Rust": Vector3(.96,.81,.66),
	"Steel": Vector3(1.9,2.0,2.14), "Copper": Vector3(2.48,1.02,.45)
}
enum Finish { IRONWORK, BRICK, ROCK, TIE, BED, CROWN, PAINTWORK, ROOF }
var receivers := []
var textures := {}
var roof: Vector4
var pitch: float
var last_pulse := Vector4.ZERO
var last_weather := Vector3.INF
var last_drift := Vector2.INF


func setup(game, yard: Dictionary) -> void:
	var zone: Node3D = game.get_parent()
	var set_node := game.get_node("YardSet") as Node3D
	pitch = deg_to_rad(yard.pitch)
	roof = Vector4(yard.front, yard.rear, deg_to_rad(yard.angles[0]) - .5 * pitch, pitch * yard.angles.size())
	for name in PARTS:
		var node := zone.get_node(name + "/Mesh") as MeshInstance3D
		if not node.visible:
			continue
		var mesh: Mesh = node.mesh
		for i in mesh.get_surface_count():
			if name == "Services" and i in set_node.emptied:
				continue
			var original := mesh.surface_get_material(i) as StandardMaterial3D
			var id := original.resource_name
			if id in ["Stencil", "Warning", "Letter", "Lamp"]:
				continue
			var active := node.get_active_material(i)
			var baked: Texture2D
			if active is ShaderMaterial:
				baked = active.get_shader_parameter("irradiance")
			elif id == "Oil":
				baked = original.emission_texture
			if not baked:
				continue
			var paint := floor_material(id) if id in ["Oil","Concrete","Wet"] else material(original, name)
			paint.set_shader_parameter("irradiance", baked)
			paint.set_shader_parameter("wash", PAPER)
			bind_shelter(paint)
			receivers.append([node, i, paint])
	bind()


func bind_shelter(material: ShaderMaterial) -> void:
	material.set_shader_parameter("roof_layout", roof)
	material.set_shader_parameter("bay_pitch", pitch)


# CPU equivalent of shelter.gdshaderinc, used by impacts and sound.
func exposure_at(point: Vector3, slope: Vector2) -> float:
	if point.z > -6. or point.y > 8.2:
		return 1.
	var ground := Vector2(point.x, point.z)
	var h := 6.90 + (ground.length() - roof.x) * .087
	var q := ground - maxf(.0, h - point.y) * slope
	if slope.length_squared() > .0:
		h = 6.90 + (q.length() - roof.x) * .087
		q = ground - maxf(.0, h - point.y) * slope
	var r := q.length()
	if r < roof.x - 1.2 or r > roof.y + 1.2:
		return 1.
	var a := atan2(q.x, -q.y) - roof.z
	var side := minf(a, roof.w - a) * r
	var offset := absf(fposmod(a, pitch) - .5 * pitch)
	r *= (1. - .5 * offset * offset) / (1. - .125 * pitch * pitch)
	var border := minf(minf(r - roof.x + .50, roof.y + .55 - r), side)
	h = 6.90 + (r - roof.x) * .087
	var under := smoothstep(-.42, .45, border) * smoothstep(.0, .14, h - point.y)
	var skylight := minf(minf(r - 22., 26.7 - r), (.5 * pitch - .05235988 - offset) * r)
	return 1. - under * (1. - smoothstep(-.22, .23, skylight))


func bind() -> void:
	for receiver in receivers:
		receiver[0].set_surface_override_material(receiver[1], receiver[2])


func update(weather: Vector3, wind: Vector3, pulse: Vector4, delta: float) -> void:
	var drift := Vector2(wind.x, wind.z) * .021
	# Airborne rain follows the wind. A shower leaves its wet footprint in
	# place while the water evaporates, even if the wind then reverses.
	if last_drift.is_finite() and weather.x > .001:
		drift = last_drift.lerp(drift, 1. - exp(-delta * 2.1 * weather.y))
	if weather.x <= .001 and weather.y <= .001:
		drift = Vector2.ZERO
	var coating := weather != last_weather
	var flow := not drift.is_equal_approx(last_drift)
	var lightning := pulse != last_pulse
	if coating or flow or lightning:
		for receiver in receivers:
			if coating:
				receiver[2].set_shader_parameter("weather", weather)
			if lightning:
				receiver[2].set_shader_parameter("sky_pulse", pulse)
			if flow:
				receiver[2].set_shader_parameter("drift", drift)
		last_pulse = pulse
		last_weather = weather
		last_drift = drift


func image(id: String, map: String) -> Texture2D:
	var file := MAPS + id + "_" + map + "_1k.jpg"
	if not textures.has(file):
		textures[file] = load(file)
	return textures[file]


func floor_material(id: String) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("apron.gdshader")
	paint.set_shader_parameter("slab", image(SLAB, "diff"))
	paint.set_shader_parameter("slab_normal", image(SLAB, "nor_gl"))
	paint.set_shader_parameter("soil", image(SOIL, "diff"))
	paint.set_shader_parameter("soil_normal", image(SOIL, "nor_gl"))
	paint.set_shader_parameter("soil_arm", image(SOIL, "arm"))
	paint.set_shader_parameter("pit", id != "Concrete")
	paint.set_shader_parameter("oil", id == "Oil")
	return paint


func material(original: StandardMaterial3D, part: String) -> ShaderMaterial:
	var id := original.resource_name
	var kind := Finish.IRONWORK
	var maps := IRON
	var tile := 1.65
	var tint: Vector3 = STAIN.get(id, Vector3.ONE)
	var metal := .28
	var gloss := .07
	var deck := part == "Rails"
	if id in ["Brick", "BrickDark"]:
		kind = Finish.BRICK
		maps = "red_bricks_04"
		tile = 3.06
		tint = Vector3(1.41, 1.86, 2.38) * (.61 if id == "BrickDark" else 1.)
	elif id in ["Stone","Mesa","Ochre"]:
		kind = Finish.ROCK
		maps = SLAB
		tile = 1.54
		tint = Vector3(2.66, 3.1, 3.29)
	elif id == "Timber":
		kind = Finish.TIE
		maps = "rough_wood"
		tile = .73
		tint = Vector3(.96, .78, .62)
	elif id == "Ballast":
		kind = Finish.BED
		maps = "gravel_stones"
		tile = 1.96
		tint = Vector3(1.28, 1.10, .97)
	elif id == "Rail" or (deck and id == "Steel"):
		kind = Finish.CROWN
		tile = .93
		tint = Vector3(.82, .68, .56)
	elif id in PAINT:
		kind = Finish.PAINTWORK
		var c := original.albedo_color.srgb_to_linear()
		tint = Vector3(c.r, c.g, c.b)
	elif id == "RoofTile" or (id == "Rust" and part == "Shed9"):
		kind = Finish.ROOF
		maps = "rusty_corrugated_iron"
		tint = Vector3(1.05, 1.86, 2.02)
	elif id == "Steel" or id == "Copper":
		metal = .55
		gloss = .19
	if kind in [Finish.BRICK, Finish.ROCK, Finish.TIE, Finish.BED]:
		metal = 0.
		gloss = 0.
	var paint := ShaderMaterial.new()
	paint.shader = preload("finish.gdshader")
	paint.set_shader_parameter("finish", kind)
	paint.set_shader_parameter("pigment", image(maps, "diff"))
	paint.set_shader_parameter("relief", image(maps, "nor_gl"))
	paint.set_shader_parameter("arm", image(SOIL if maps in [SLAB, "rusty_corrugated_iron"] else maps, "arm"))
	paint.set_shader_parameter("tint", tint)
	paint.set_shader_parameter("tile_m", tile)
	paint.set_shader_parameter("metal", metal)
	paint.set_shader_parameter("gloss", gloss)
	paint.set_shader_parameter("deck", deck)
	paint.set_shader_parameter("hall_light", 1. if part in ["RoundhouseBays", "Roof"] else 0.)
	return paint
