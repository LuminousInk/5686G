shader_type spatial;
render_mode cull_disabled, blend_add, depth_draw_never, unshaded, shadows_disabled, fog_disabled;

// This billboarding is visual only. The emitter still owns the shot transform.
uniform vec4 tint : source_color = vec4(1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	float span = length(MODEL_MATRIX[0].xyz);
	mat4 face = mat4(INV_VIEW_MATRIX[0] * span, INV_VIEW_MATRIX[1] * span,
		INV_VIEW_MATRIX[2] * span, MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * face;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float t = smoothstep(0.0, 1.0, strength);
	float r = length(p);
	float core = 1.0 - smoothstep(0.0, 0.056 + 0.106 * t, r);
	float disc = max(0.0, 1.0 - r);
	float haze = pow(disc, 4.0);
	float streak = 1.0 - smoothstep(0.0, 0.046, abs(p.y));
	float flare = streak * disc * disc * t;
	ALBEDO = tint.rgb * (haze * 1.55 + flare * 1.32) + vec3(0.84, 1.0, 0.94) * core * 2.1;
	ALPHA = t * 0.96;
}
