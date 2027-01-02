shader_type spatial;
// The plain painted finish from hardware.gd, with its values stored per corner
// so that fixed pieces of different colors can share one mesh.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
void fragment() {
	// UV holds red and green, UV2 holds blue and metal. All are linear.
	ALBEDO = vec3(UV, UV2.x);
	METALLIC = UV2.y;
	ROUGHNESS = .84 - .48*UV2.y;
	SPECULAR = .24 + .24*UV2.y;
}
