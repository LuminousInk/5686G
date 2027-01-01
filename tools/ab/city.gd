extends RefCounted
var calls := 0
# A calm day for three views, then the first again the morning after a storm.
func set_on(_tree, _zone, on: bool) -> void:
	RenderingServer.global_shader_parameter_set("storm",Vector4(.9 if calls>=6 else 0.0,0,Weather.HEADING.x,Weather.HEADING.y))
	for skin in load("res://world/civic.gd").materials.values():
		if skin is ShaderMaterial:
			skin.set_shader_parameter("weathering",1.0 if on else 0.0)
	print("AB city weathering=",on," after_storm=",calls>=6)
	calls += 1
