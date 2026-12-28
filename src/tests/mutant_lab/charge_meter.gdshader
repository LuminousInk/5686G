shader_type spatial;
render_mode cull_back, depth_draw_opaque;

// Each enamel window stores its fill threshold in U and its height in V.
uniform vec4 tint : source_color = vec4(1.0, 0.55, 0.14, 1.0);
uniform float reserve : hint_range(0.0, 1.0) = 1.0;
uniform float activity : hint_range(0.0, 1.0) = 0.0;
uniform float warning : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float lit = step(UV.x, reserve);
	float curve = 1.0 - abs(UV.y * 2.0 - 1.0);
	vec3 glass = vec3(0.038, 0.016, 0.013);
	ALBEDO = mix(glass, tint.rgb * 0.66, lit);
	EMISSION = tint.rgb * (lit * (1.5 + 1.1 * curve) + activity * (0.12 + 0.35 * curve));
	// Run a separate timing strip along the rim. Empty windows stay dark
	// through the centre even when a nearly empty gun starts to wind up.
	float ready = smoothstep(0.0, 0.12, warning) * smoothstep(UV.x - 0.1, UV.x, warning);
	float rim = 1.0 - smoothstep(0.24, 0.62, curve);
	EMISSION += mix(tint.rgb, vec3(1.0), 0.8) * ready * rim * 3.1;
	ROUGHNESS = 0.35;
	METALLIC = 0.13;
}
