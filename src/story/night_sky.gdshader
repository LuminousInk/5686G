shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled, depth_draw_never, blend_mix;

// Laid over the afternoon sky as the act goes on: deep blue, a low moon, stars that hold still.
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec3 moon = vec3(-0.45, 0.42, -0.78);
uniform vec3 sun = vec3(-0.79, 0.48, -0.37);
varying vec3 way;

void vertex() {
	way = VERTEX;
	POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * VERTEX, 1.0);
	POSITION.z = mix(CLIP_SPACE_FAR, 1.0, 0.0000006) * POSITION.w;
}

float hash(vec3 p) {
	p = fract(p * 0.3183 + vec3(0.11, 0.27, 0.41));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec3 d = normalize(way);
	float up = max(d.y, 0.0);
	vec3 sky = mix(vec3(0.072, 0.095, 0.145), vec3(0.008, 0.013, 0.030), smoothstep(0.0, 0.48, up));
	// The last band of dust follows the key light and recedes after dusk.
	float west = max(0.0, dot(d.xz, normalize(sun.xz)));
	sky += vec3(0.15, 0.056, 0.018) * exp(-up * 14.0) * west * west * (1.0 - 0.74 * amount);
	vec3 cell = d * 190.0;
	vec3 id = floor(cell);
	float pick = hash(id);
	float dot_size = length(fract(cell) - 0.5);
	float star = step(0.9945, pick) * (1.0 - smoothstep(0.05, 0.42, dot_size));
	sky += vec3(0.85, 0.9, 1.0) * star * (0.25 + 1.1 * hash(id + 7.0)) * smoothstep(0.03, 0.25, up);
	float near = dot(d, normalize(moon));
	float disc = smoothstep(0.99955, 0.99968, near);
	sky += vec3(0.30, 0.34, 0.40) * pow(max(near, 0.0), 300.0) * 0.35;
	sky = mix(sky, vec3(0.92, 0.90, 0.82), disc);
	ALBEDO = sky;
	ALPHA = amount;
}
