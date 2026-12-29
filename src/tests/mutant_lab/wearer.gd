extends RefCounted
## One independently posed actor. The parent owns its lifetime and clock.

const Cast = preload("res://tests/mutant_lab/cast.gd")
const Fitting = preload("res://tests/mutant_lab/fitting.gd")
const Heat = preload("res://tests/mutant_lab/heat_rig.gd")
const Assets = preload("res://tests/mutant_lab/heat_assets.gd")
const Template = preload("res://tests/mutant_lab/actor_template.gd")
const Display = preload("res://tests/mutant_lab/detail_display.gd")
const Yard = preload("res://tests/mutant_lab/rail_yard.gd")

var body: Node3D
var visual: Node3D
var actor := Cast.new()
var display := Display.new()
var heat := Heat.new()
var fit := Fitting.new()
var label := ""
var phase := 0.0
var shape := ""
var impact := -1.0
var active := false
var holding := false
var surfaces: Array[Mesh] = []


func _shape() -> String:
	var data := fit.garment.item.mesh.surface_get_arrays(0)
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	for field in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_INDEX]:
		hash.update(data[field].to_byte_array())
	return hash.finish().hex_encode()


func open(parent: Node3D, template: Template, assets: Assets, row: Dictionary) -> bool:
	if is_instance_valid(body) or not parent.is_inside_tree():
		return false
	visual = template.instance(actor)
	if not visual:
		return false
	body = Node3D.new()
	body.hide()
	body.add_child(visual)
	parent.add_child(body)
	for mesh in actor.meshes:
		mesh.layers = Yard.SUBJECT_LAYER
	var player := actor.animator
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.play(player.get_animation_list()[0], 0.0)
	player.seek(0.0, true)
	if not fit.attach(visual, actor, row.kit.path, row.kit.sha256) or \
			not display.attach(actor, template.packet) or not heat.attach(fit, row.heat.path, row.heat.sha256, assets):
		return false
	shape = _shape()
	for part in display.meshes:
		surfaces.append(part.mesh)
	label = row.name
	phase = float(row.phase) * fit.pair.idle.animation.length
	active = true
	return true


func _showing_detail() -> bool:
	if not active or not display.active or display.meshes.size() != surfaces.size():
		return false
	for i in surfaces.size():
		var part := display.meshes[i]
		var base: MeshInstance3D = actor.meshes[i]
		if not is_instance_valid(part) or not is_instance_valid(base) or not part.visible or base.visible or \
				part.mesh != surfaces[i] or part.skin != base.skin or part.get_node_or_null(part.skeleton) != actor.skeleton:
			return false
	return not surfaces.is_empty()


func sample(clock: float, distance: float) -> bool:
	if holding or not _showing_detail() or not is_finite(clock) or clock < 0.0:
		return false
	var local := clock + phase
	var hit := clock - impact if impact >= 0.0 else -1.0
	if hit < 0.0 or hit >= fit.pair.hurt.animation.length:
		hit = -1.0
	return fit.sample(local, hit) and heat.sample(local, distance)


func react(clock: float) -> bool:
	if holding or not active or not is_finite(clock) or clock < 0.0:
		return false
	if impact >= 0.0 and clock >= impact and clock - impact < fit.pair.hurt.animation.length:
		return false
	impact = clock
	return true


func close() -> void:
	holding = false
	active = false
	surfaces.clear()
	if is_instance_valid(body):
		heat.detach()
		display.detach()
		fit.detach()
		body.free()
	body = null
	visual = null
