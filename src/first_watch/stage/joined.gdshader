shader_type spatial;
// The plain painted finish from hardware.gd, with its values stored per corner
// so that fixed pieces of different colors can share one mesh.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
void fragment() {
	// UV holds red and green, UV2 holds blue and metal. The phone renderer
	// lights the painted color as it is, and the others want it linear.
	vec3 tint = vec3(UV, UV2.x);
	ALBEDO = OUTPUT_IS_SRGB ? tint : mix(pow((tint + .055)/1.055, vec3(2.4)), tint/12.92, lessThan(tint, vec3(.04045)));
	METALLIC = UV2.y;
	ROUGHNESS = .84 - .48*UV2.y;
	SPECULAR = .24 + .24*UV2.y;
}
