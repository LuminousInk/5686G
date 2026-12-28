extends RefCounted
## Legacy mounts detach the saddle. A whole release keeps the original
## visible on the carrier while the two hands open and leave it.

const Rotor = preload("res://tests/mutant_lab/prop_rotor.gd")
const Held = preload("res://tests/mutant_lab/held.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const COUNT := 3
const SADDLE := 2
const WHOLE := "mutant-lab-whole-drop-1"
const SUPPORTED := [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT,
		Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]
var original: MeshInstance3D
var neutral := Transform3D.IDENTITY
var pieces: Array[MeshInstance3D] = []
var separated := false
var whole := false
var retained: ArrayMesh


static func _build(arrays: Array, used: PackedInt32Array, faces: PackedInt32Array,
		material: Material) -> ArrayMesh:
	var result := ArrayMesh.new()
	var fields: Array = []
	fields.resize(Mesh.ARRAY_MAX)
	for slot in Mesh.ARRAY_INDEX:
		var channel: Variant = arrays[slot]
		if channel == null:
			continue
		if slot not in SUPPORTED:
			return null
		var width := 4 if slot == Mesh.ARRAY_TANGENT else 1
		if channel.size() != width * arrays[Mesh.ARRAY_VERTEX].size():
			return null
		var copy: Variant = channel.slice(0, 0)
		copy.resize(used.size() * width)
		for i in used.size():
			for j in width:
				copy[i * width + j] = channel[used[i] * width + j]
		fields[slot] = copy
	fields[Mesh.ARRAY_INDEX] = faces
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, fields)
	if result.get_surface_count() != 1:
		return null
	result.surface_set_material(0, material)
	return result


static func divide(mesh: ArrayMesh, groups: Array, pin: String) -> Array[ArrayMesh]:
	if not mesh or mesh.get_surface_count() != 1 or mesh.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES:
		return []
	var arrays := mesh.surface_get_arrays(0)
	if not arrays[Mesh.ARRAY_INDEX] is PackedInt32Array or not arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
		return []
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if indices.size() != groups.size() * 3 or Rotor.checksum(indices) != pin:
		return []
	var owners := PackedInt32Array()
	owners.resize(arrays[Mesh.ARRAY_VERTEX].size())
	owners.fill(-1)
	var remap := PackedInt32Array()
	remap.resize(owners.size())
	var used: Array[PackedInt32Array] = []
	var faces: Array[PackedInt32Array] = []
	for group in COUNT:
		used.append(PackedInt32Array())
		faces.append(PackedInt32Array())
	for face in groups.size():
		if not Take._integer(groups[face], COUNT):
			return []
		var group := int(groups[face])
		for k in 3:
			var index := indices[face * 3 + k]
			if index < 0 or index >= owners.size():
				return []
			if owners[index] == -1:
				owners[index] = group
				remap[index] = used[group].size()
				used[group].append(index)
			elif owners[index] != group:
				return []  # Refuse to tear a shared edge.
			faces[group].append(remap[index])
	if -1 in owners:
		return []
	var output: Array[ArrayMesh] = []
	for group in COUNT:
		if faces[group].is_empty():
			return []
		var part := _build(arrays, used[group], faces[group], mesh.surface_get_material(0))
		if not part:
			return []
		output.append(part)
	return output


static func matches(mesh: ArrayMesh, pin: String) -> bool:
	if not mesh or mesh.get_surface_count() != 1 or mesh.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES:
		return false
	var indices: Variant = mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	return indices is PackedInt32Array and not indices.is_empty() and indices.size() % 3 == 0 and \
			Rotor.checksum(indices) == pin


func mount(gear: Held, data: Dictionary, cache: Dictionary) -> bool:
	if original or not gear.intact():
		return false
	var nodes := gear.support.find_children("*", "MeshInstance3D", true, false)
	if nodes.size() != 1 or not nodes[0].visible:
		return false
	var sample := nodes[0] as MeshInstance3D
	var mesh := sample.mesh as ArrayMesh
	if not mesh or sample.skin or sample.material_override or sample.get_surface_override_material(0):
		return false
	if data.format == WHOLE:
		if not gear.rotor or not gear.carrier.is_ancestor_of(sample) or not matches(mesh, data.indices):
			return false
		whole = true
		original = sample
		retained = mesh
		return true
	if not cache.has(mesh):
		var split := divide(mesh, data.groups, data.indices)
		if split.size() != COUNT:
			return false
		cache[mesh] = {"pin": data.indices, "groups": data.groups.duplicate(), "parts": split}
	var record: Dictionary = cache[mesh]
	if record.pin != data.indices or record.groups != data.groups:
		return false
	var cursor: Node3D = sample
	while cursor != gear.carrier:
		if not cursor:
			return false
		neutral = cursor.transform * neutral
		cursor = cursor.get_parent() as Node3D
	if not neutral.is_finite() or neutral.basis.determinant() <= 0:
		return false
	original = sample
	for i in COUNT:
		var part := MeshInstance3D.new()
		part.layers = sample.layers
		part.cast_shadow = sample.cast_shadow
		part.mesh = record.parts[i]
		part.transform = neutral
		part.hide()
		pieces.append(part)
		var parent := gear.carrier if i == SADDLE else gear.wearer.visual
		parent.add_child(part)
	return true


func intact(gear: Held) -> bool:
	if whole:
		return is_instance_valid(original) and original.visible and original.mesh == retained and \
				gear.carrier.is_ancestor_of(original) and pieces.is_empty()
	if not is_instance_valid(original) or original.visible == separated or pieces.size() != COUNT:
		return false
	for i in COUNT:
		var part := pieces[i]
		var parent := gear.carrier if i == SADDLE else gear.wearer.visual
		if not is_instance_valid(part) or not part.mesh or part.get_parent() != parent or part.visible != separated:
			return false
	return true


func display(active: bool) -> void:
	separated = active
	if is_instance_valid(original):
		original.visible = whole or not active
	for part in pieces:
		if is_instance_valid(part):
			part.visible = active


func detach() -> void:
	display(false)
	for part in pieces:
		if is_instance_valid(part):
			part.free()
	pieces.clear()
	original = null
	whole = false
	retained = null
	neutral = Transform3D.IDENTITY
