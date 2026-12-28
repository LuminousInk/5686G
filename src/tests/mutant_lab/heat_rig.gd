extends RefCounted
## Cosmetic effects for a fitted wearer. Call sample after posing the skeleton
## and before drawing. Never advances the source player or an animation state.

const Assets = preload("res://tests/mutant_lab/heat_assets.gd")
const Fitting = preload("res://tests/mutant_lab/fitting.gd")
const Source = preload("res://tests/mutant_lab/heat_source.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const Yard = preload("res://tests/mutant_lab/rail_yard.gd")
const FLAME = preload("res://tests/mutant_lab/heat.gdshader")
const SPARKS := 24
const CULL := 18.0
enum Quality { OFF, ECONOMY, FULL }

var fit: Fitting
var holder: Node3D
var jets: Array[Dictionary] = []
var sparks: MultiMeshInstance3D
var quality := Quality.FULL


func _surface(node: GeometryInstance3D) -> void:
	node.layers = Yard.SUBJECT_LAYER
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(node)


func _outlet(row: Dictionary, assets: Assets) -> void:
	if row.kind != "cinders":
		var volume := MeshInstance3D.new()
		volume.mesh = assets.volume
		var material := ShaderMaterial.new()
		material.shader = FLAME
		material.set_shader_parameter("eddies", assets.eddies)
		material.set_shader_parameter("phase", row.phase)
		material.set_shader_parameter("pilot", row.kind == "pilot")
		volume.material_override = material
		row["volume"] = volume
		row["material"] = material
		_surface(volume)
	var light := OmniLight3D.new()
	light.light_color = Color(0.22, 0.63, 1.0) if row.kind == "pilot" else Color(1.0, 0.38, 0.065)
	light.light_cull_mask = Yard.SUBJECT_LAYER
	light.shadow_enabled = false
	light.omni_range = clampf(row.radius * 6.0, 0.28, 1.1)
	light.light_specular = 0.31
	holder.add_child(light)
	row["light"] = light


func attach(garment: Fitting, path: String, pin: String, assets: Assets = null) -> bool:
	if fit:
		return false
	var rows := Source.parse(garment, Take.read(path, pin))
	if rows.is_empty():
		return false
	if not assets:
		assets = Assets.new()
	if not assets.prepare():
		return false
	fit = garment
	holder = Node3D.new()
	holder.name = "WearableHeat"
	holder.hide()
	fit.visual.add_child(holder)
	jets = rows
	var count := 0
	for row in jets:
		_outlet(row, assets)
		if row.kind != "pilot":
			count += SPARKS
	if count > 0:
		sparks = MultiMeshInstance3D.new()
		sparks.multimesh = MultiMesh.new()
		sparks.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		sparks.multimesh.mesh = assets.fleck
		sparks.multimesh.instance_count = count
		sparks.multimesh.visible_instance_count = 0
		_surface(sparks)
	return true


func _field(row: Dictionary, center: Vector3, clock: float, distance: float, strength: float) -> void:
	var t: float = clock + row.phase
	var flick := 1.0 + 0.081 * sin(t * 7.37) + 0.084 * sin(t * 11.19) + 0.032 * sin(t * 23.0)
	var h: float = row.height * flick * lerpf(0.35, 1.0, strength)
	var radius: float = row.radius
	if row.has("volume"):
		var steps := 17 if distance < 6.0 else 9
		if quality == Quality.ECONOMY:
			steps = 8
		if distance > 11.0:
			steps = 5
		var volume: MeshInstance3D = row.volume
		volume.scale = Vector3(radius * 3.95, h, radius * 3.95)
		volume.position = center + Vector3.UP * h * 0.5
		var mat: ShaderMaterial = row.material
		mat.set_shader_parameter("clock", clock)
		mat.set_shader_parameter("drift", Vector2(0.074 * sin(t * 1.43), -0.132))
		mat.set_shader_parameter("samples", steps)
		mat.set_shader_parameter("opacity", strength * (1.0 - smoothstep(14.0, CULL, distance)))
	var light: OmniLight3D = row.light
	light.visible = quality == Quality.FULL and distance < 7.0
	if light.visible:
		var energy := 0.13 if row.kind == "cinders" else 0.57
		light.position = center + Vector3.UP * h * 0.19
		light.light_energy = strength * energy * flick * flick * (1.0 - smoothstep(5.0, 7.0, distance))


func _embers(row: Dictionary, p: Vector3, clock: float, start: int, visibility: float) -> int:
	if row.kind == "pilot" or visibility <= 0.0:
		return start
	var phase: float = row.phase
	var t := clock + phase
	var count := SPARKS if quality == Quality.FULL else SPARKS / 3
	for i in count:
		var age := fposmod(t * (0.68 + 0.22 * sin(phase + 1.44 * i)) + i * 0.6180339, 1.0)
		var angle := i * 2.39996 + 1.08 * age
		var radial := Vector3(cos(angle), 0.0, sin(angle))
		var xz := radial * float(row.radius) * (0.28 + 1.19 * age)
		var rise: float = row.height * (1.55 * age - 0.4 * age * age)
		var d := p + xz + Vector3(0.06 * age * age, rise, -0.15 * age * age)
		var size := 0.0095 * (0.3 + 0.7 * absf(sin(i * 1.71))) * sin(PI * age) * visibility
		var axes := Basis(Vector3.FORWARD, 0.28 * sin(angle)).scaled(Vector3(size, 1.88 * size, size))
		sparks.multimesh.set_instance_transform(start + i, Transform3D(axes, d))
	return start + count


func sample(clock: float, distance: float, strength := 1.0) -> bool:
	if not fit or not is_instance_valid(holder):
		return false
	if not fit.ready or not is_instance_valid(fit.garment.item) or not is_instance_valid(fit.pair.rig):
		holder.hide()
		return false
	if not is_finite(clock) or not is_finite(distance) or distance < 0.0 or not (strength >= 0.0 and strength <= 1.0):
		holder.hide()
		return false
	holder.visible = fit.dressed and fit.garment.item.visible and quality != Quality.OFF and distance < CULL and strength > 0.0
	if not holder.visible:
		return true
	var skeleton := fit.pair.rig
	var frame := holder.global_transform.affine_inverse() * skeleton.global_transform
	var visible := strength * (1.0 - smoothstep(6.0, 8.0, distance))
	var count := 0
	for jet in jets:
		var center: Vector3 = frame * skeleton.get_bone_global_pose(jet.joint) * jet.socket
		if not center.is_finite():
			holder.hide()
			return false
		_field(jet, center, clock, distance, strength)
		count = _embers(jet, center, clock, count, visible)
	if sparks:
		sparks.visible = count > 0
		sparks.multimesh.visible_instance_count = count
	return true


func detach() -> void:
	if is_instance_valid(holder):
		holder.free()
	jets.clear()
	holder = null
	fit = null
	sparks = null
