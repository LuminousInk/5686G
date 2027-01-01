extends SceneTree

# Real shader compilation/rendered direction fixture using the existing public
# yard normal map. This does not mount private scanned art or purport to be a
# campaign/world screenshot. Three panels: source, production helper, reference.
const MAP := "res://rendering/materials/soil_normal.png"
const W := 128
const H := 128


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":
		push_error("Actual Forward+ display required for normal chart fixture")
		quit(1)
		return
	var source := load(MAP) as Texture2D
	if source==null or source.get_width()<2 or source.get_height()<2:
		push_error("Existing public normal map absent")
		quit(1)
		return
	var view := SubViewport.new()
	view.size = Vector2i(W*3,H)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.use_taa = false
	root.add_child(view)
	var stage := Node3D.new()
	view.add_child(stage)
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://world/yard_ground.gdshaderinc"
uniform sampler2D source_normal : hint_normal, repeat_enable, filter_linear;
void fragment() {
	float panel = floor(UV.x*3.0);
	vec2 at = vec2(fract(UV.x*3.0),UV.y);
	vec3 sample_normal = texture(source_normal,at).rgb;
	mat2 turn = mat2(vec2(0.8,0.6),vec2(-0.6,0.8));
	vec3 result = ground_chart_normal(sample_normal,turn);
	vec2 n = sample_normal.rg*2.0-1.0;
	vec3 reference = vec3(vec2(0.8*n.x-0.6*n.y,0.6*n.x+0.8*n.y)*0.5+0.5,sample_normal.b);
	ALBEDO = panel<1.0 ? sample_normal : (panel<2.0 ? result : reference);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("source_normal",source)
	var card := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(3.,1.)
	quad.material = material
	card.mesh = quad
	stage.add_child(card)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	stage.add_child(camera)
	camera.position = Vector3(0.,0.,2.)
	camera.look_at(Vector3.ZERO)
	camera.make_current()
	for frame in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	if image==null or image.is_empty() or image.get_size()!=Vector2i(W*3,H):
		push_error("Invalid actual normal chart render")
		quit(1)
		return
	var max_error := 0.
	var max_blue_error := 0.
	var difference_count := 0
	var pixels := 0
	for y in range(4,H-4):
		for x in range(4,W-4):
			var a := image.get_pixel(x,y)
			var b := image.get_pixel(x+W,y)
			var c := image.get_pixel(x+W*2,y)
			max_error = maxf(max_error,maxf(absf(b.r-c.r),maxf(absf(b.g-c.g),absf(b.b-c.b))))
			max_blue_error = maxf(max_blue_error,absf(a.b-b.b))
			if maxf(absf(a.r-b.r),absf(a.g-b.g))>2./255.:
				difference_count += 1
			pixels += 1
	var ok := max_error<=2./255. and max_blue_error<=2./255. and difference_count>pixels/20.
	var folder := OS.get_environment("QA_DIR")
	if not folder.is_empty():
		if image.save_png(folder.path_join("normal_chart.png"))!=OK:
			ok = false
	print("GROUND_CHART_RESULT ",JSON.stringify({"passed":ok,"renderer":RenderingServer.get_current_rendering_method(),"device":RenderingServer.get_video_adapter_name(),"source_sha256":FileAccess.get_sha256(MAP),"source_width":source.get_width(),"source_height":source.get_height(),"actual_pixels":pixels,"nonflat_changed":difference_count,"max_reference_error_rgb8":max_error*255.,"max_blue_error_rgb8":max_blue_error*255.}))
	await process_frame
	quit(0 if ok else 1)
