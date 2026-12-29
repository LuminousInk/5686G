extends RefCounted
## Reuse the verified source geometry for distant shadows. The source nodes
## stay hidden. Only the high-detail meshes can contribute to the color pass.

const Arsenal = preload("res://tests/mutant_lab/arsenal.gd")
const Equipment = preload("res://tests/mutant_lab/equipment_shadow.gd")
const Schedule = preload("res://tests/mutant_lab/guard_schedule.gd")
const Wearer = preload("res://tests/mutant_lab/wearer.gd")
const NORMAL := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
const OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
const ONLY := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
const NEAR := 7.0
const FAR := 9.0


class Row:
	var wearer: Wearer
	var equipment: Equipment
	var casters: Array[MeshInstance3D] = []
	var distant := false


var rows: Array[Row] = []


static func far_enough(distance: float, distant: bool) -> bool:
	return is_finite(distance) and distance >= (NEAR if distant else FAR)


static func _prepare(row: Row) -> bool:
	var wearer := row.wearer
	if not wearer._showing_detail() or not wearer.fit.garment.mobile:
		return false
	for i in wearer.display.meshes.size():
		var display := wearer.display.meshes[i]
		var base: MeshInstance3D = wearer.actor.meshes[i]
		if display.cast_shadow != NORMAL or base.transform != display.transform or \
				base.get_parent() != display.get_parent() or base.skeleton != display.skeleton or \
				base.mesh.surface_get_array_index_len(0) > display.mesh.surface_get_array_index_len(0):
			return false
		var caster := MeshInstance3D.new()
		caster.name = "Shadow%d" % i
		caster.hide()
		caster.cast_shadow = ONLY
		caster.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		caster.mesh = base.mesh
		caster.material_override = display.get_active_material(0)
		caster.layers = display.layers
		caster.skin = display.skin
		caster.skeleton = display.skeleton
		caster.transform = display.transform
		display.get_parent().add_child(caster)
		row.casters.append(caster)
		if caster.get_node_or_null(caster.skeleton) != wearer.actor.skeleton:
			return false
	return true


func attach(arsenal: Arsenal) -> bool:
	if not rows.is_empty() or not arsenal or arsenal.items.is_empty():
		return false
	for gear in arsenal.items:
		var row := Row.new()
		rows.append(row)
		row.wearer = gear.wearer
		if not _prepare(row):
			close()
			return false
		var pack := Equipment.new()
		if pack.mount(gear):
			row.equipment = pack
	return true


static func _change(row: Row, distant: bool) -> bool:
	var display := row.wearer.display
	if not display.active or row.casters.size() != display.meshes.size() or \
			row.casters.size() != display.originals.size():
		return false
	for i in row.casters.size():
		var high := display.meshes[i]
		var caster := row.casters[i]
		var base := display.originals[i]
		if not is_instance_valid(high) or not is_instance_valid(caster) or caster.cast_shadow != ONLY or \
				not is_instance_valid(base) or caster.mesh != base.mesh or caster.skin != high.skin or \
				caster.skeleton != high.skeleton or caster.transform != high.transform or \
				caster.visible != row.distant or high.cast_shadow != (OFF if row.distant else NORMAL):
			return false
		if row.distant != distant:
			caster.visible = distant
			high.cast_shadow = OFF if distant else NORMAL
	row.distant = distant
	return true


func step(eye: Camera3D) -> bool:
	# Geometry quality only depends on the eye that is actually rendering.
	# A zoom or a cut to a close camera restores full casting immediately.
	for row in rows:
		var body := row.wearer.body
		var distance := 0.0
		if eye and is_instance_valid(body) and body.is_visible_in_tree():
			distance = Schedule.effective(INF, body.global_position, eye)
		if not _change(row, far_enough(distance, row.distant)):
			close()
			return false
		if row.equipment and not row.equipment.step(eye, row.distant):
			row.equipment = null
	return true


func close() -> void:
	for row in rows:
		if row.equipment:
			row.equipment.close()
		for i in row.casters.size():
			if is_instance_valid(row.casters[i]):
				row.casters[i].free()
			var display := row.wearer.display.meshes
			if i < display.size() and is_instance_valid(display[i]):
				display[i].cast_shadow = NORMAL
	rows.clear()
