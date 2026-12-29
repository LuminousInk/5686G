extends RefCounted
## One shadow draw for opaque pieces on the same rigid mount. Keep the
## original meshes, materials, charge response and ray contacts in place.

const Held = preload("res://tests/mutant_lab/held.gd")
const Finish = preload("res://tests/mutant_lab/equipment_finish.gdshader")
const NORMAL := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
const OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
const ONLY := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
const LIMIT := 65535


class Piece:
	var node: MeshInstance3D
	var surface: ArrayMesh
	var material: Material
	var relative := Transform3D.IDENTITY


class Link:
	var node: Node3D
	var parent: Node3D
	var local: Transform3D


var pieces: Array[Piece] = []
var chain: Array[Link] = []
var origin: Node3D
var muzzle: Marker3D
var caster: MeshInstance3D
var geometry: ArrayMesh
var active := false


static func _opaque(part: MeshInstance3D) -> bool:
	if not part.visible or part.skin or part.cast_shadow != NORMAL or part.material_overlay or \
			part.transparency != 0.0 or part.visibility_range_begin > 0.0 or part.visibility_range_end > 0.0:
		return false
	var mesh := part.mesh as ArrayMesh
	if not mesh or mesh.get_surface_count() != 1 or part.get_blend_shape_count() > 0 or \
			mesh.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES:
		return false
	return _fixed(part.get_active_material(0))


static func _fixed(material: Material) -> bool:
	if not material or material.next_pass:
		return false
	if material is ShaderMaterial:
		return (material as ShaderMaterial).shader == Finish
	var base := material as StandardMaterial3D
	return base and base.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and \
			base.cull_mode == BaseMaterial3D.CULL_DISABLED and not base.grow and \
			base.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED


func _collect() -> bool:
	var known := {}
	var vertices := 0
	var indices := 0
	for part: MeshInstance3D in origin.find_children("*", "MeshInstance3D", true, false):
		if not _opaque(part):
			continue
		var entry := Piece.new()
		entry.node = part
		entry.surface = part.mesh
		entry.material = part.get_active_material(0)
		vertices += entry.surface.surface_get_array_len(0)
		indices += entry.surface.surface_get_array_index_len(0)
		if vertices > LIMIT or indices > LIMIT * 3 or (pieces and pieces[0].node.layers != part.layers):
			return false
		# Collect immutable local transforms only. The mount itself moves
		# through the firing, recoil, release and landing tracks.
		var node: Node3D = part
		while node != origin:
			if not node or node.top_level or not node.visible:
				return false
			if not known.has(node):
				var link := Link.new()
				link.node = node
				link.parent = node.get_parent() as Node3D
				link.local = node.transform
				chain.append(link)
				known[node] = true
			entry.relative = node.transform * entry.relative
			node = node.get_parent() as Node3D
		if not entry.relative.is_finite() or entry.relative.basis.determinant() <= 0.0:
			return false
		pieces.append(entry)
	return pieces.size() > 1


func _geometry() -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var corners := PackedInt32Array()
	for piece in pieces:
		var arrays := piece.surface.surface_get_arrays(0)
		var xyz: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if not arrays[Mesh.ARRAY_INDEX] is PackedInt32Array or not arrays[Mesh.ARRAY_NORMAL] is PackedVector3Array:
			return null
		var outward: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var faces: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if xyz.size() != outward.size() or faces.is_empty() or faces.size() % 3:
			return null
		var offset := points.size()
		var normal_basis := piece.relative.basis.inverse().transposed()
		points.append_array(piece.relative * xyz)
		for n in outward:
			normals.append((normal_basis * n).normalized())
		for index in faces:
			corners.append(offset + index)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_INDEX] = corners
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	if mesh.get_surface_count() != 1:
		return null
	var material := StandardMaterial3D.new()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, material)
	return mesh


func mount(gear: Held) -> bool:
	if origin or not gear or gear.rotor or not gear.intact():
		return false
	origin = gear.item
	muzzle = gear.emitter
	geometry = _geometry() if _collect() else null
	if not geometry:
		close()
		return false
	caster = MeshInstance3D.new()
	caster.name = "EquipmentShadow"
	caster.hide()
	caster.layers = pieces[0].node.layers
	caster.cast_shadow = ONLY
	caster.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	caster.mesh = geometry
	origin.add_child(caster)
	return true


func _intact() -> bool:
	for link in chain:
		var node := link.node
		if not is_instance_valid(node) or node.get_parent() != link.parent or not node.visible or \
				node.transform != link.local or node.top_level:
			return false
	var layers := caster.layers
	var mode := OFF if active else NORMAL
	for piece in pieces:
		var part := piece.node
		if part.mesh != piece.surface or part.get_active_material(0) != piece.material or \
				part.layers != layers or part.cast_shadow != mode or part.material_overlay or part.skin or \
				part.transparency != 0.0 or part.visibility_range_begin > 0.0 or part.visibility_range_end > 0.0:
			return false
		if not _fixed(piece.material):
			return false
	return true


func step(eye: Camera3D, distant: bool) -> bool:
	if not is_instance_valid(caster) or not is_instance_valid(muzzle) or not is_instance_valid(origin) or \
			caster.get_parent() != origin or caster.transform != Transform3D.IDENTITY or caster.top_level or \
			caster.cast_shadow != ONLY or caster.mesh != geometry or caster.visible != active or \
			caster.material_override or caster.material_overlay or caster.skin:
		close()
		return false
	var enable := distant and eye and origin.is_visible_in_tree() and eye.is_position_in_frustum(muzzle.global_position)
	if (active or enable) and not _intact():
		close()
		return false
	if active != enable:
		for p in pieces:
			p.node.cast_shadow = OFF if enable else NORMAL
		caster.visible = enable
		active = enable
	return true


func close() -> void:
	if active:
		for p in pieces:
			if is_instance_valid(p.node):
				p.node.cast_shadow = NORMAL
	if is_instance_valid(caster):
		caster.free()
	active = false
	caster = null
	geometry = null
	origin = null
	muzzle = null
	pieces.clear()
	chain.clear()
