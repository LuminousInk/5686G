shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, fog_disabled;

// A torn star of burning powder: white core, amber petals. Blended, not added, so it still reads on bright sand.
uniform vec3 tint : source_color = vec3(1.0, 0.6, 0.2);
uniform float spin = 0.0;

void vertex() {
	mat4 face = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * face * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 at = (UV - 0.5) * 2.0;
	float far = length(at);
	float turn = atan(at.y, at.x) + spin;
	float petals = 0.30 + 0.38 * pow(abs(cos(turn * 2.5)), 5.0) + 0.16 * pow(abs(cos(turn * 3.5 + spin * 3.0)), 9.0);
	float flame = 1.0 - smoothstep(petals * 0.25, petals, far);
	float core = 1.0 - smoothstep(0.04, 0.26, far);
	float halo = pow(max(0.0, 1.0 - far), 3.0) * 0.35;
	ALBEDO = mix(tint * vec3(2.6, 1.5, 0.7), vec3(4.0, 3.5, 2.6), core);
	ALPHA = clamp(flame * 0.95 + halo, 0.0, 1.0);
}
