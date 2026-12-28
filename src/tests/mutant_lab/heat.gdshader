shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, fog_disabled;

// Trace only the part of a live camera ray inside a unit box. Local field
// coordinates remain stable when the kit turns. No screen or depth copies.
uniform sampler3D eddies : repeat_enable, filter_linear;
uniform float clock = 0.0;
uniform float phase = 0.0;
uniform vec2 drift = vec2(0.0);
uniform int samples : hint_range(4, 18) = 14;
uniform bool pilot = false;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
varying vec3 local_point;
varying flat vec3 eye;

void vertex() {
	local_point = VERTEX;
	eye = (inverse(MODEL_MATRIX) * INV_VIEW_MATRIX[3]).xyz;
}

float turbulence(vec3 p, float t) {
	vec3 q = p * vec3(4.86, 6.12, 4.86);
	q.y -= t * 4.90;
	vec4 low = textureLod(eddies, q / 32.0, 0.0);
	q += 2.05 * (low.yzw - vec3(0.5));
	vec4 mid = textureLod(eddies, (q * 2.43 + vec3(2.3, -t * 1.7, 6.1)) / 32.0, 0.0);
	if (samples <= 9) {
		return 0.65 * low.x + 0.35 * mid.z;
	}
	vec4 high = textureLod(eddies, (q * 5.5 + vec3(t, -3.1 * t, 4.1)) / 32.0, 0.0);
	return 0.58 * low.x + 0.31 * mid.z + 0.11 * high.y;
}

vec3 fire_color(float heat) {
	if (pilot) {
		vec3 glow = mix(vec3(0.04, 0.19, 1.3), vec3(0.06, 1.9, 4.6), smoothstep(0.0, 0.32, heat));
		return mix(glow, vec3(5.7, 8.1, 9.0), smoothstep(0.24, 0.9, heat));
	}
	vec3 hot = mix(vec3(1.77, 0.019, 0.0003), vec3(4.7, 0.38, 0.003), smoothstep(0.0, 0.36, heat));
	hot = mix(hot, vec3(8.0, 2.95, 0.18), smoothstep(0.26, 0.75, heat));
	return mix(hot, vec3(9.0, 6.0, 1.7), smoothstep(0.68, 1.0, heat));
}

void fragment() {
	vec3 ray = normalize(local_point - eye);
	vec3 direction = mix(vec3(-1.0), vec3(1.0), step(vec3(0.0), ray));
	vec3 hit = (0.5 * direction - local_point) * direction / max(abs(ray), vec3(0.00001));
	float span = max(0.0001, min(hit.x, min(hit.y, hit.z)));
	float t = clock + phase;
	vec3 delta = ray * span / float(samples);
	float optical = span * 7.8 / float(samples);
	vec3 radiance = vec3(0.0);
	float remaining = 1.0;
	for (int k = 0; k < 18; k++) {
		if (k >= samples || remaining < 0.022) {
			break;
		}
		vec3 p = local_point + (float(k) + 0.5) * delta;
		float y = p.y + 0.5;
		vec2 wobble = vec2(0.044 * sin(y * 8.8 - 4.0 * t + phase), 0.051 * sin(y * 7.2 - 5.3 * t));
		p.xz -= drift * (y * y) + wobble * (0.1 + 1.3 * y);
		float n = turbulence(p, t);
		float r = length(p.xz);
		float core = 1.0 - y * 1.5 - r * 4.03 + (n - 0.51) * (0.94 + 3.12 * y);
		float plume = smoothstep(-0.056, 0.092, core) * (1.0 - smoothstep(0.73, 0.95, y));
		float heat = clamp(-0.027 + core * 0.88 + (0.48 - y) * 0.29 + 0.46 * (n - 0.5), 0.0, 1.0);
		float haze = max(0.0, 1.0 - 2.38 * r - 1.04 * y + 0.67 * (n - 0.52));
		float soot = smoothstep(0.12, 0.58, y) * (1.0 - smoothstep(0.63, 0.984, y));
		soot *= smoothstep(0.05, 0.41, 0.72 - 1.77 * r + (n - 0.6) * 2.8 - 0.51 * y);
		float density = 1.55 * plume + 0.20 * haze + 0.41 * soot;
		float alpha = 1.0 - exp(-density * optical);
		vec3 tip = pilot ? vec3(0.008, 0.059, 0.37) : vec3(0.5, 0.076, 0.006);
		vec3 col = fire_color(heat) * plume * 1.55 + tip * 0.20 * haze + vec3(0.058, 0.046, 0.043) * soot * 0.41;
		radiance += col * (alpha * remaining) / max(0.0001, density);
		remaining *= 1.0 - alpha;
	}
	ALPHA = clamp(1.0 - remaining, 0.0, 1.0) * opacity;
	ALBEDO = radiance / max(0.001, 1.0 - remaining);
}
