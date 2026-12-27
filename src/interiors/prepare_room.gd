@tool
extends EditorScript

# Run from the script editor with a saved static interior open. Bake only
# the authored shell. Sector proxies and player structures live outside it.
func _run() -> void:
	var room := get_scene()
	const profile = preload("res://world/garden.gd")
	if not room or room.scene_file_path.get_base_dir()!="res://interiors" or room.scene_file_path.get_file().get_basename() not in profile.ROOMS:
		push_warning("Open a saved corridor room in res://interiors first.")
		return
	var gi := room.get_node_or_null("LightmapGI") as LightmapGI
	if not gi:
		gi = LightmapGI.new()
		gi.name = "LightmapGI"
		room.add_child(gi)
		gi.owner = room
	profile.configure(gi)
	var count := 0
	for mesh in room.find_children("*","MeshInstance3D"):
		if mesh.gi_mode!=GeometryInstance3D.GI_MODE_STATIC:
			continue
		if mesh.has_meta("asset_tag") or mesh.has_meta("instance_id"):
			push_warning("Keep swappable assets outside the static interior.")
			return
		for i in mesh.mesh.get_surface_count():
			if mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_TEX_UV2]==null:
				push_warning("Generate lightmap UV2 in import settings for "+str(mesh.name))
				return
		count += 1
	if count==0:
		push_warning("No static geometry to bake.")
		return
	var key := "rendering/lightmapping/denoising/denoiser"
	ProjectSettings.set_setting(key,1) # Intel OIDN for this editor session
	EditorInterface.save_scene()
	EditorInterface.edit_node(gi)
	print("Interior prepared. Use Bake Lightmaps in the 3D toolbar, then save the scene.")
