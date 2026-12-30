extends RefCounted

# Two-sided painted metal. Text stays fixed to its surface when the player moves.
static var sheet: StandardMaterial3D
static var labels := {}


static func plate(parent: Node3D, slot: int, at: Vector3, wide: float, high: float, yaw := 0.) -> MeshInstance3D:
	if not sheet:
		sheet = StandardMaterial3D.new()
		sheet.albedo_texture = preload("res://afterstorm/workshop/plates.png")
		sheet.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		sheet.roughness = .61
		sheet.metallic = .12
	if not labels.has(slot):
		var art := SurfaceTool.new()
		art.begin(Mesh.PRIMITIVE_TRIANGLES)
		var tile := Vector2(slot%4,slot/4)
		for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
			art.set_uv((tile+Vector2(.005,.005)+uv*.99)*.25)
			art.set_normal(Vector3.BACK)
			art.add_vertex(Vector3(uv.x-.5,.5-uv.y,0))
		art.set_material(sheet)
		labels[slot] = art.commit()
	var sign := MeshInstance3D.new()
	sign.name = "Enamel"
	sign.mesh = labels[slot]
	sign.position = at
	sign.scale = Vector3(wide,high,1)
	sign.rotation.y = yaw
	sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sign.layers |= Visuals.BOUNCED
	sign.visibility_range_end = 65.
	parent.add_child(sign)
	return sign


static func lamp(parent: Node3D, spot: Vector3, reach: float, tint: Color) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = spot
	light.omni_range = reach
	light.light_color = tint
	light.light_volumetric_fog_energy = .42
	light.light_indirect_energy = 0.
	light.light_bake_mode = Light3D.BAKE_DISABLED
	light.light_energy = 0.
	light.distance_fade_enabled = true
	light.distance_fade_begin = 43.
	light.distance_fade_length = 16.
	parent.add_child(light)
	return light


static func lens(root: Node3D, id: String, color: Color) -> StandardMaterial3D:
	var part := root.find_child(id,true,false) as MeshInstance3D
	var material := StandardMaterial3D.new()
	material.albedo_color = color.darkened(.64)
	material.roughness = .21
	material.metallic_specular = .87
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = .06
	part.material_override = material
	return material
