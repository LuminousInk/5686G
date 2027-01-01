extends RefCounted
func set_on(_tree, _zone, on: bool) -> void:
	for skin in load("res://world/civic.gd").materials.values():
		if skin is ShaderMaterial:
			skin.set_shader_parameter("soft_corner",1.0 if on else 0.0)
