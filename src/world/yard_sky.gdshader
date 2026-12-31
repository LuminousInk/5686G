shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled, depth_draw_never, blend_mix;

// Thin high cloud and a few broken banks over the physical sky.
uniform vec3 sun = vec3(0.0, 0.4, 1.0);
// A photographed fair-weather sky where the art is present; its own sun sits at `photo_sun` across the picture.
uniform sampler2D photo : source_color, filter_linear, repeat_enable;
uniform bool pictured = false;
uniform float photo_sun = 0.598;
uniform float photo_span = 0.5234;
uniform vec3 hour = vec3(1.0);
uniform bool low_detail = false;
varying vec3 way;

void vertex() {
	way = VERTEX;
	POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * VERTEX, 1.0);
	POSITION.z = POSITION.w * mix(CLIP_SPACE_FAR, 1.0, 0.0000005);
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

vec3 seen_sky(vec3 d) {
	vec3 light = normalize(sun);
	float turn = (atan(d.x, -d.z) - atan(light.x, -light.z)) / TAU + photo_sun;
	float high = asin(clamp(d.y, -1.0, 1.0));
	vec2 at = vec2(fract(turn), clamp((0.5 - high / PI) / photo_span, 0.002, 0.998));
	vec3 sky = textureLod(photo, at, 0.0).rgb;
	// Dust in the air takes most of the blue and leaves the light yellow.
	sky = mix(vec3(dot(sky, vec3(0.2126, 0.7152, 0.0722))), sky, 0.62) * vec3(1.10, 1.0, 0.76);
	sky = mix(sky, vec3(0.72, 0.59, 0.36), 0.13);
	float toward = max(dot(d, light), 0.0);
	vec3 haze = mix(vec3(0.74, 0.61, 0.43), vec3(0.95, 0.77, 0.50), pow(toward, 3.0));
	sky = mix(sky, haze, 0.88 * exp(-max(d.y, 0.0) * 9.0));
	return sky + vec3(1.0, 0.86, 0.66) * (0.10 * pow(toward, 6.0) + 0.55 * pow(toward, 60.0) + 6.0 * smoothstep(0.99985, 0.99994, toward));
}

vec3 open_sky(vec3 d) {
	float up = max(d.y, 0.0);
	vec3 light = normalize(sun);
	float toward = clamp(dot(d, light), 0.0, 1.0);
	// A longer path through dust at grazing angles, warmest toward the sun.
	vec3 dust = mix(vec3(0.72, 0.59, 0.43), vec3(1.00, 0.74, 0.44), pow(toward, 3.0));
	vec3 blue = mix(vec3(0.45, 0.53, 0.61), vec3(0.13, 0.23, 0.37), smoothstep(0.05, 0.85, up));
	vec3 sky = mix(blue, dust, exp(-up * 9.0));
	float disc = smoothstep(0.99985, 0.99994, toward);
	sky += vec3(1.0, 0.80, 0.54) * (0.32 * pow(toward, 5.0) + 1.2 * pow(toward, 90.0) + 5.0 * disc);
	if (up <= 0.015) return sky;
	// Project onto a flat ceiling so clouds run together toward the skyline.
	vec2 plane = d.xz / (up + 0.10);
	float seen = smoothstep(0.015, 0.16, up);
	if (low_detail) {
		float thin = smoothstep(0.45, 0.78, cloud(plane * vec2(0.42, 1.5), 3));
		return mix(sky, vec3(0.91, 0.84, 0.73), thin * 0.55 * seen);
	}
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
	sky = mix(sky, vec3(0.96, 0.90, 0.82), veil * seen);
	return mix(sky, tone, bank * 0.90 * seen);
}

void fragment() {
	vec3 d = normalize(way);
	ALBEDO = (pictured ? seen_sky(d) : open_sky(d)) * hour;
	ALPHA = 1.0;
}
