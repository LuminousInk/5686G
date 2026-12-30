extends MeshInstance3D

var material := ShaderMaterial.new()
var random := RandomNumberGenerator.new()


func _init() -> void:
	random.seed = 653374
	material.shader = preload("plume.gdshader")
	material.render_priority = 4
	var quad := QuadMesh.new()
	quad.material = material
	quad.size = Vector2(.41,.41)
	mesh = quad
	extra_cull_margin = .55
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	top_level = true
	hide()


func ignite(at: Vector3, way: Vector3, color: Color, width: float, electric: bool) -> void:
	global_position = at
	material.set_shader_parameter("spin",random.randf()*TAU)
	material.set_shader_parameter("axis",way)
	material.set_shader_parameter("tint",color)
	material.set_shader_parameter("phase",0.)
	material.set_shader_parameter("charge",1. if electric else 0.)
	scale = Vector3.ONE*width*random.randf_range(.91,1.11)
	show()


func after(time: float) -> void:
	if time>=1.:
		hide()
	else:
		material.set_shader_parameter("phase",time)
