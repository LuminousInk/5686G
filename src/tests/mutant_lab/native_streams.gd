extends RefCounted
## Shared by the private witnesses. Each palette element is four xyz columns.


static func pose(output: FileAccess, sk: Skeleton3D, skin: Skin,
		offset := Transform3D.IDENTITY) -> bool:
	for i in skin.get_bind_count():
		var joint := skin.get_bind_bone(i)
		if joint < 0:
			return false
		var transform := offset * sk.get_bone_global_pose(joint) * skin.get_bind_pose(i)
		output.store_buffer(PackedVector3Array([
			transform.basis.x, transform.basis.y, transform.basis.z, transform.origin
		]).to_byte_array())
	return true


static func surfaces(mesh: Mesh, output: FileAccess, cast) -> bool:
	var seen := {}
	output.store_32(mesh.get_surface_count())
	for i in mesh.get_surface_count():
		var material := mesh.surface_get_material(i) as StandardMaterial3D
		if not material:
			return false
		for texture: Texture2D in [material.albedo_texture, material.normal_texture,
				material.roughness_texture, material.metallic_texture]:
			if not texture or seen.has(texture):
				continue
			var file := texture.resource_name.replace(" • ", "-") + ".png"
			var key := "textures/" + file
			if not cast.catalog.files.has(key):
				return false
			var original := Image.load_from_file(cast.directory.path_join(key))
			var loaded := texture.get_image()
			if not loaded or loaded.get_size() != Vector2i(1024, 1024):
				return false
			original.convert(Image.FORMAT_RGBA8)
			loaded.convert(Image.FORMAT_RGBA8)
			if loaded.get_data() != original.get_data():
				return false
			seen[texture] = key
		var streams := mesh.surface_get_arrays(i)
		for index in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES,
				Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_INDEX]:
			var bytes: PackedByteArray = streams[index].to_byte_array()
			output.store_32(bytes.size())
			output.store_buffer(bytes)
	return seen.size() == 9
