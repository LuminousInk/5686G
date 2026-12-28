shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled, depth_draw_never, blend_mix;

// Thin high cloud and a few broken banks over the physical sky.
uniform vec3 sun = vec3(0.0, 0.4, 1.0);
varying vec3 way;

void vertex() {
	way = VERTEX;
	POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * VERTEX, 1.0);
	POSITION.z = POSITION.w * 0.0000005;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float cloud(vec2 p, int octaves) {
	float sum = 0.0;
	float part = 0.5;
	for (int i = 0; i < octaves; i++) {
		sum += part * value(p);
		p = mat2(vec2(1.62, 1.18), vec2(-1.18, 1.62)) * p + 7.3;
		part *= 0.5;
	}
	return sum;
}

void fragment() {
	vec3 d = normalize(way);
	float up = max(d.y, 0.0);
	vec3 light = normalize(sun);
	float toward = max(dot(d, light), 0.0);
	// Pale dust at the skyline, washed blue overhead.
	vec3 sky = mix(vec3(0.80, 0.70, 0.55), vec3(0.42, 0.50, 0.56), smoothstep(0.0, 0.20, up));
	sky = mix(sky, vec3(0.16, 0.25, 0.37), smoothstep(0.12, 0.85, up));
	sky += vec3(1.0, 0.78, 0.50) * (0.42 * pow(toward, 5.0) + 1.6 * pow(toward, 90.0));
	// Project onto a flat ceiling so clouds run together toward the skyline.
	vec2 plane = d.xz / (up + 0.10);
	vec2 bend = vec2(cloud(plane * 0.55, 3), cloud(plane * 0.55 + 9.0, 3));
	float high = cloud(plane * vec2(0.42, 1.5) + bend * 1.7, 6);
	float veil = smoothstep(0.46, 0.80, high) * 0.62;
	vec2 at = plane * 0.95 + bend * 1.25 + 3.1;
	float body = cloud(at, 6);
	float bank = smoothstep(0.535, 0.70, body);
	// Compare with the density a step sunward for a lit side and a shaded belly.
	float side = cloud(at + normalize(light.xz) * 0.16, 5);
	float lit = clamp(0.55 + (body - side) * 3.4, 0.0, 1.0);
	vec3 tone = mix(vec3(0.40, 0.385, 0.40), vec3(1.10, 1.00, 0.86), lit);
	tone += vec3(0.9, 0.66, 0.4) * pow(toward, 8.0) * 0.6;
	float seen = smoothstep(0.015, 0.16, up);
	sky = mix(sky, vec3(0.96, 0.90, 0.82), veil * seen);
	sky = mix(sky, tone, bank * 0.90 * seen);
	ALBEDO = sky * 1.0;
	ALPHA = 1.0;
}
