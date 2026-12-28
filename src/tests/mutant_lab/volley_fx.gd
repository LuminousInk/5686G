extends WeaponVfxPool
## Share the game's tracer, impact, smoke and light budget. Overlapping shots
## keep their own brief muzzle sprites until the original flash time expires.

var extras: Array[MeshInstance3D] = []
var tips: Array[Node3D] = []
var left := PackedFloat32Array()
var slot := 0
var impact: CPUParticles3D
var fresh := false
var saved_speeds := {}


func reserve(count: int) -> void:
	if not impact:
		var temper := Gradient.new()
		temper.colors = PackedColorArray([Color(1.0, 0.92, 0.82), Color(0.38, 0.055, 0.008)])
		for group: Array in bursts:
			var sparks: CPUParticles3D = group[0]
			sparks.color_ramp = temper
			sparks.scale_amount_min = 0.68
			sparks.scale_amount_max = 1.15
			var grain := sparks.mesh as BoxMesh
			grain.size = Vector3(0.011, 0.112, 0.011)
			grain.material.albedo_color = Color(6.2, 3.1, 1.2)
		impact = VfxParts.puff(self, 4, 0.23, 0.018, 0.084)
		impact.one_shot = true
		impact.explosiveness = 1.0
		impact.color = LOOK.blood.dust
		impact.initial_velocity_min = 0.4
		impact.initial_velocity_max = 1.2
	while extras.size() < count - 1:
		var copy := flare.duplicate(0) as MeshInstance3D
		copy.mesh = flare.mesh.duplicate()
		copy.mesh.material = flare.mesh.material.duplicate()
		add_child(copy)
		copy.hide()
		extras.append(copy)
		tips.append(null)
		left.append(0.0)


func muzzle(tip: Node3D, at: Vector3, tint: Color, size := 1.0) -> void:
	if flash_left > 0.0 and not extras.is_empty():
		var copy := extras[slot]
		copy.global_transform = flare.global_transform
		var paint := flare.mesh.material as ShaderMaterial
		for param in ["tint", "spin"]:
			copy.mesh.material.set_shader_parameter(param, paint.get_shader_parameter(param))
		left[slot] = flash_left
		tips[slot] = follow
		copy.show()
		slot = (slot + 1) % extras.size()
	var plume: CPUParticles3D = smokes[next.smoke]
	plume.show()
	super.muzzle(tip, at, tint, size)
	# These props face +Z. Smoke drifts up and away from the wearer.
	plume.direction = (Vector3.UP + tip.global_basis.z.normalized() * 0.57).normalized()
	plume.color = Color(0.62, 0.59, 0.55, 0.13)


func align_flashes() -> void:
	# Run after all poses. Only the short flash follows recoil. The ray,
	# tracer and released smoke keep the actual firing position.
	if flash_left > 0.0 and is_instance_valid(follow) and follow.is_inside_tree():
		flare.global_position = follow.global_position
		flash.global_position = follow.global_position
	for i in extras.size():
		if left[i] > 0.0 and is_instance_valid(tips[i]) and tips[i].is_inside_tree():
			extras[i].global_position = tips[i].global_position


func burst(kind: String, at: Vector3, normal: Vector3) -> void:
	# The receiving capsule is at the camera. Six world-sized bursts on the
	# same tick would obscure the next tell. Keep each hit event and one puff.
	if kind != "blood" or not impact:
		if LOOK.has(kind):
			var group: Array = bursts[next.burst]
			group[0].visible = LOOK[kind].sparks > 0
			group[1].visible = LOOK[kind].chips > 0
			group[2].show()
		super.burst(kind, at, normal)
	elif not fresh:
		fresh = true
		impact.show()
		impact.global_position = at + normal * 0.03
		impact.direction = normal
		impact.restart()


func hold_particles(halt: bool) -> void:
	# Tracers and flashes already follow the manual encounter tick.
	# Godot advances the CPU particles separately on rendered frames.
	if halt and saved_speeds.is_empty():
		for node in get_children():
			if node is CPUParticles3D:
				saved_speeds[node] = node.speed_scale
				node.speed_scale = 0.0
	elif not halt:
		for node in saved_speeds:
			if is_instance_valid(node):
				node.speed_scale = saved_speeds[node]
		saved_speeds.clear()


func clear() -> void:
	hold_particles(false)
	super.clear()
	fresh = false
	follow = null
	slot = 0
	for node in get_children():
		if node is CPUParticles3D:
			node.emitting = false
			node.hide()
	flare.hide()
	flash.light_energy = 0.0
	for i in extras.size():
		left[i] = 0.0
		tips[i] = null
		extras[i].hide()


func _process(delta: float) -> void:
	fresh = false
	super._process(delta)
	for i in extras.size():
		if left[i] <= 0.0:
			continue
		left[i] = maxf(0.0, left[i] - delta)
		if left[i] == 0.0:
			tips[i] = null
			extras[i].hide()
