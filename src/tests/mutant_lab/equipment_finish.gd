extends RefCounted
## Optional response masks for approved, rigid equipment surfaces. The native
## meshes, color textures, UVs and materials stay intact. Only instances change.

const Take = preload("res://tests/mutant_lab/take_player.gd")
const Paths = preload("res://tests/mutant_lab/private_paths.gd")
const Line = preload("res://tests/mutant_lab/lineup_source.gd")
const Paint = preload("res://tests/mutant_lab/equipment_finish.gdshader")
const Halo = preload("res://tests/mutant_lab/charge_glow.gdshader")
const Yard = preload("res://tests/mutant_lab/rail_yard.gd")
const FORMAT := "mutant-lab-finish-1"
const PIXELS := 1024 * 1024
const FIELDS := ["format", "loadout", "tint", "diameter", "travel", "rows"]
const SURFACE := ["index", "name", "edge", "mask", "metallic", "roughness", "delay"]

var parts: Array[MeshInstance3D] = []
var paints: Array[ShaderMaterial] = []
var lamps: Array[ShaderMaterial] = []
var offsets := PackedFloat32Array()
var flare: MeshInstance3D
var halo: ShaderMaterial
var anchor: Marker3D
var travel := 0.0
var pixels := 0
var strength := 0.0
var pulse := 0.0
var emission := Color.BLACK


static func _between(value: Variant, low: float, high: float) -> bool:
	return Take._scalar(value) and low <= value and value <= high


static func _row(row: Variant) -> bool:
	if not row is Dictionary or row.size() != SURFACE.size() or not row.has_all(SURFACE):
		return false
	if not Take._integer(row.index, 1024) or not row.name is String or row.name.is_empty():
		return false
	if not Take._integer(row.edge, 513) or int(row.edge) not in [64, 128, 256, 512]:
		return false
	if not Line._reference(row.mask) or not Paths.external(row.mask.path):
		return false
	return _between(row.metallic, 0.0, 1.0) and _between(row.roughness, 0.15, 1.0) and \
			(_between(row.delay, 0.0, 0.8) or _between(row.delay, -1.0, -1.0))


static func cost(plan: Dictionary) -> int:
	if plan.size() != FIELDS.size() or not plan.has_all(FIELDS):
		return 0
	if not plan.format is String or plan.format != FORMAT or not Take._digest(plan.loadout):
		return 0
	if not Take._vector(plan.tint, 3) or not _between(plan.diameter, 0, 1) or not _between(plan.travel, 0, 0.5):
		return 0
	for value in plan.tint:
		if not _between(value, 0.0, 1.0):
			return 0
	if not plan.rows is Array or plan.rows.size() > 32:
		return 0
	var count := 0
	var active := false
	var used := {}
	for row in plan.rows:
		if not _row(row) or used.has(int(row.index)):
			return 0
		used[int(row.index)] = true
		active = active or row.delay >= 0
		count += int(row.edge) * int(row.edge)
	return count if active and count <= PIXELS else 0


static func _texture(mask: Dictionary, edge: int, active: bool) -> Texture2D:
	var file := FileAccess.open(mask.path, FileAccess.READ)
	if not file or file.get_length() != edge * edge * 4:
		return null
	var data := file.get_buffer(file.get_length())
	file.close()
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(data)
	if data.size() != edge * edge * 4 or hash.finish().hex_encode() != mask.sha256:
		return null
	var image := Image.create_from_data(edge, edge, false, Image.FORMAT_RGBA8, data)
	if not image or image.is_invisible() == active or image.generate_mipmaps() != OK:
		return null
	return ImageTexture.create_from_image(image)


func _paint(part: MeshInstance3D, row: Dictionary, tint: Color) -> bool:
	if not part.mesh or part.mesh.get_surface_count() != 1 or part.material_override or not part.visible:
		return false
	if not (part.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_TEX_UV):
		return false
	var mat := part.get_active_material(0) as StandardMaterial3D
	if not mat or mat.resource_name != row.name or not mat.albedo_texture or mat.normal_enabled:
		return false
	if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or mat.cull_mode != BaseMaterial3D.CULL_DISABLED:
		return false
	if mat.uv1_scale != Vector3.ONE or mat.uv1_offset != Vector3.ZERO:
		return false
	var map := _texture(row.mask, int(row.edge), row.delay >= 0)
	if not map:
		return false
	var paint := ShaderMaterial.new()
	paint.shader = Paint
	paint.set_shader_parameter("enamel", mat.albedo_texture)
	paint.set_shader_parameter("base", mat.albedo_color)
	paint.set_shader_parameter("response", map)
	paint.set_shader_parameter("metal", row.metallic)
	paint.set_shader_parameter("finish_roughness", row.roughness)
	paint.set_shader_parameter("tint", tint)
	parts.append(part)
	paints.append(paint)
	if row.delay >= 0:
		lamps.append(paint)
		offsets.append(row.delay)
	return true


func _glow(diameter: float, tint: Color) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * diameter
	halo = ShaderMaterial.new()
	halo.shader = Halo
	halo.set_shader_parameter("tint", tint)
	flare = MeshInstance3D.new()
	flare.layers = Yard.SUBJECT_LAYER
	flare.mesh = quad
	flare.material_override = halo
	flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flare.hide()
	anchor.add_child(flare)


func attach(item: Node3D, emitter: Marker3D, pin: String, plan: Dictionary) -> bool:
	if anchor or not item or not emitter:
		return false
	var size := cost(plan)
	if not size or plan.loadout != pin:
		return false
	var tint := Color(plan.tint[0], plan.tint[1], plan.tint[2])
	var meshes := item.find_children("*", "MeshInstance3D", true, false)
	for row in plan.rows:
		var index := int(row.index)
		if index >= meshes.size() or not _paint(meshes[index], row, tint):
			detach()
			return false
	for i in parts.size():
		parts[i].material_override = paints[i]
	anchor = emitter
	pixels = size
	travel = plan.travel
	if plan.diameter > 0.0:
		_glow(plan.diameter, tint)
	return true


func intact() -> bool:
	if not is_instance_valid(anchor) or not anchor.is_inside_tree():
		return false
	if halo and (not is_instance_valid(flare) or flare.get_parent() != anchor or flare.material_override != halo):
		return false
	for i in parts.size():
		if not is_instance_valid(parts[i]) or parts[i].material_override != paints[i] or not parts[i].visible:
			return false
	return true


func drive(level: float, flash: float, color: Color) -> void:
	if strength == level and pulse == flash and emission == color:
		return
	for i in lamps.size():
		if color != emission:
			lamps[i].set_shader_parameter("burst", color)
		lamps[i].set_shader_parameter("power", smoothstep(offsets[i], 1.0, level))
		lamps[i].set_shader_parameter("pulse", flash)
	if halo and is_instance_valid(flare):
		flare.visible = level > 0.0
		flare.position.z = -travel * (1.0 - smoothstep(0.12, 0.8, level))
		halo.set_shader_parameter("strength", level)
	strength = level
	pulse = flash
	emission = color


func detach() -> void:
	if is_instance_valid(flare):
		flare.free()
	for i in parts.size():
		if is_instance_valid(parts[i]) and parts[i].material_override == paints[i]:
			parts[i].material_override = null
	halo = null
	anchor = null
	parts.clear()
	paints.clear()
	lamps.clear()
	offsets.clear()
	travel = 0.0
	pixels = 0
	strength = 0.0
	pulse = 0.0
	emission = Color.BLACK
