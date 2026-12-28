shader_type spatial;
render_mode cull_back, depth_draw_opaque;

// Each enamel window stores its fill threshold in U and its height in V.
uniform vec4 tint : source_color = vec4(1.0, 0.55, 0.14, 1.0);
uniform float reserve : hint_range(0.0, 1.0) = 1.0;
uniform float activity : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float lit = step(UV.x, reserve);
	float curve = 1.0 - abs(UV.y * 2.0 - 1.0);
	vec3 glass = vec3(0.038, 0.016, 0.013);
	ALBEDO = mix(glass, tint.rgb * 0.66, lit);
	EMISSION = tint.rgb * (lit * (1.5 + 1.1 * curve) + activity * (0.12 + 0.35 * curve));
	ROUGHNESS = 0.35;
	METALLIC = 0.13;
}
