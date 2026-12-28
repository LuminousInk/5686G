extends RefCounted
## Little-endian CPU streams for comparison with the supplied GLB. Internal
## scratch only. The launcher owns the private temporary directory.


static func surface_data(output: FileAccess, meshes: Array[MeshInstance3D]) -> bool:
	var surfaces := 0
	var skin := meshes[0].skin
	for item in meshes:
		if item.skin != skin:
			return false
		surfaces += item.mesh.get_surface_count()
	output.store_32(surfaces)
	for item in meshes:
		for i in item.mesh.get_surface_count():
			var arrays := item.mesh.surface_get_arrays(i)
			for field in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES,
					Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_INDEX]:
				if arrays[field] == null:
					return false
				var bytes: PackedByteArray = arrays[field].to_byte_array()
				output.store_32(bytes.size())
				output.store_buffer(bytes)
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
