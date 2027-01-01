extends RefCounted
func set_on(_tree, zone, on: bool) -> void:
	var seen := {}
	for node in zone.find_children("*","GeometryInstance3D",true,false):
		var skins := [node.material_override]
		if node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh:
			skins.append(node.multimesh.mesh.surface_get_material(0))
		for skin in skins:
			if skin is ShaderMaterial and skin.shader and skin.shader.resource_path.get_file() in ["scrub.gdshader","canopy.gdshader"]:
				skin.set_shader_parameter("leaf_light",1.0 if on else 0.0)
				seen[skin] = true
	var sprig = load("res://world/civic.gd").materials.get("sprig")
	if sprig:
		sprig.backlight_enabled = on
	print("AB leaf materials=",seen.size()," sprig=",sprig!=null)
