extends RefCounted
## Little-endian CPU streams for comparison with the supplied GLB. Internal
## scratch only. The launcher owns the private temporary directory.

const MAGIC := "MLW2"


static func surface_data(output: FileAccess, meshes: Array[MeshInstance3D]) -> bool:
	var surfaces := 0
	var skin := meshes[0].skin
	for item in meshes:
		if item.skin != skin:
			return false
		surfaces += item.mesh.get_surface_count()
	output.store_buffer(MAGIC.to_ascii_buffer())
	output.store_32(surfaces)
	for item in meshes:
		for i in item.mesh.get_surface_count():
			var arrays := item.mesh.surface_get_arrays(i)
			for field in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES,
					Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_INDEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT]:
				if arrays[field] == null:
					if field in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT]:
						output.store_32(0)
						continue
					return false
				var bytes: PackedByteArray = arrays[field].to_byte_array()
				output.store_32(bytes.size())
				output.store_buffer(bytes)
	return output.get_error() == OK


static func _matrix(t: Transform3D) -> Array:
	var b := t.basis
	return [b.x.x, b.y.x, b.z.x, t.origin.x,
		b.x.y, b.y.y, b.z.y, t.origin.y,
		b.x.z, b.y.z, b.z.z, t.origin.z]


static func rest_data(output: FileAccess, visual: Node3D, rig: Skeleton3D, skin: Skin) -> bool:
	# A palette may omit intermediate bones. Report the complete hierarchy
	# independently of the inverse binds, including joints with no direct weight.
	var root := visual.global_transform.affine_inverse() * rig.global_transform
	var data := {"parents": [], "names": [], "rest": [], "binds": [], "inverse": []}
	for n in rig.get_bone_count():
		data.parents.append(rig.get_bone_parent(n))
		data.names.append(rig.get_bone_name(n))
		data.rest.append(_matrix(root * rig.get_bone_global_rest(n)))
	for i in skin.get_bind_count():
		data.binds.append(skin.get_bind_bone(i))
		data.inverse.append(_matrix(skin.get_bind_pose(i)))
	var packet := JSON.stringify(data, "", true, true).to_utf8_buffer()
	output.store_32(packet.size())
	output.store_buffer(packet)
	return output.get_error() == OK


static func pose(output: FileAccess, visual: Node3D, rig: Skeleton3D, skin: Skin) -> bool:
	# Keep all imported coordinate-system and unit conversions below VisualRoot.
	var root := visual.global_transform.affine_inverse() * rig.global_transform
	var palette := PackedVector3Array()
	palette.resize(4 * skin.get_bind_count())
	for bind in skin.get_bind_count():
		var joint := skin.get_bind_bone(bind)
		var x := root * rig.get_bone_global_pose(joint) * skin.get_bind_pose(bind)
		if not x.is_finite():
			return false
		palette[4 * bind] = x.basis.x
		palette[4 * bind + 1] = x.basis.y
		palette[4 * bind + 2] = x.basis.z
		palette[4 * bind + 3] = x.origin
	output.store_buffer(palette.to_byte_array())
	return output.get_error() == OK


static func record_clips(output: FileAccess, visual: Node3D, rig: Skeleton3D,
		skin: Skin, player: AnimationPlayer, meshes: Array[MeshInstance3D], rate: float) -> bool:
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if not rest_data(output, visual, rig, skin):
		return false
	var names := player.get_animation_list()
	var samples := AnimationLibrary.new()
	if player.add_animation_library(&"LabCapture", samples) != OK:
		return false
	for key in names:
		var clip := player.get_animation(key)
		var name_bytes := key.to_utf8_buffer()
		output.store_32(name_bytes.size())
		output.store_buffer(name_bytes)
		var take := key
		# Godot wraps a loop seek at its exact endpoint to time zero.
		# Sample a detached copy so the source retains its playback settings.
		if clip.loop_mode != Animation.LOOP_NONE:
			var copy := clip.duplicate() as Animation
			copy.loop_mode = Animation.LOOP_NONE
			var local := "clip_%d" % samples.get_animation_list().size()
			if samples.add_animation(local, copy) != OK:
				return false
			take = "LabCapture/" + local
		player.play(take, 0.0)
		var count := ceili(clip.length * rate - 0.0001) + 1
		output.store_32(count)
		for frame in count:
			player.seek(minf(frame / rate, clip.length), true)
			for item in meshes:
				for shape in item.get_blend_shape_count():
					if not is_zero_approx(item.get_blend_shape_value(shape)):
						push_error("Nonzero morph weights need a morph-aware comparison.")
						return false
			if not pose(output, visual, rig, skin):
				return false
	return output.get_error() == OK
