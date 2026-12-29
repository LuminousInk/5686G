shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never, depth_test_disabled, blend_mix, cull_disabled;

// The approaching wall, marched on one full-screen sheet and cut by the depth of the scene.
#include "res://weather/wall.gdshaderinc"
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform int steps = 44;
uniform float shown = 1.0;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.5, 1.0);
}

float speckle(vec2 at) {
	return fract(52.9829189 * fract(dot(at, vec2(0.06711056, 0.00583715))));
}

float field(vec3 w, float fine, out float knob) {
	float base = form(w);
	knob = lobes(w, fine);
	float reach = 60.0 + 230.0 * smoothstep(0.0, 0.45, w.y / max(tall * build, 1.0));
	return base - (knob - 0.42) * reach * build;
}

void fragment() {
	float z = texture(scene_depth, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(z, 0.0000001), 1.0);
	vec3 far_at = v.xyz / v.w;
	float stop = z <= 0.0000012 ? 9000.0 : length(far_at);
	vec3 d = normalize((INV_VIEW_MATRIX * vec4(far_at, 0.0)).xyz);
	vec3 o = CAMERA_POSITION_WORLD;
	vec3 wo = to_wall(o);
	vec3 wd = vec3(dot(d.xz, vec2(-heading.y, heading.x)), d.y, dot(d.xz, heading));
	vec3 ws = vec3(dot(sun.xz, vec2(-heading.y, heading.x)), sun.y, dot(sun.xz, heading));
	// Skip the open ground between the eye and the nose.
	float t = 0.0;
	if (wo.z > 220.0) {
		if (wd.z >= -0.0005) discard;
		t = (wo.z - 220.0) / -wd.z;
	}
	if (d.y > 0.002) stop = min(stop, (tall * build * 1.75 - o.y) / d.y);
	if (t > stop || t > 7000.0) discard;
	float grain = speckle(FRAGCOORD.xy + mod(TIME * 60.0, 64.0) * 5.588);
	float through = 1.0;
	vec3 sum = vec3(0.0);
	float seen_at = 0.0;
	t += grain * mix(1.5, 6.0, smoothstep(60.0, 300.0, wo.z));
	bool near_nose = false;
	float last = 999.0;
	float last_h = 0.0;
	int spent = 0;
	for (int i = 0; i < steps; i++) {
		if (t > stop || through < 0.02) break;
		spent = i + 1;
		vec3 w = wo + wd * t;
		float knob;
		float fine = near_nose ? smoothstep(3400.0, 500.0, t) : 0.0;
		float f = field(w, fine, knob);
		float h = clamp(w.y / max(tall * build, 1.0), 0.0, 1.0);
		last = f;
		last_h = h;
		// The crown frays into haze; the foot is dense and sharp.
		float soft = mix(9.0, 34.0, h * h) + t * 0.010;
		if (f > soft * 0.5) {
			t += max((f - soft * 0.4) * 0.60, 3.5 + t * 0.0025);
			near_nose = f < 60.0;
			continue;
		}
		float stride = 6.0 + 9.0 * h + t * 0.0045;
		float dense = clamp(0.5 - f / soft, 0.0, 1.0);
		dense *= dense * mix(0.13, 0.075, h) / (1.0 + t * 0.0004);
		// Two looks toward the sun give each boil a lit cheek and a shaded one.
		float k2;
		float s1 = field(w + ws * 24.0, fine, k2);
		float s2 = field(w + ws * 95.0, 0.0, k2);
		float face = clamp((s1 - f) / 24.0 * 0.85 + 0.22, 0.0, 1.25);
		float lit = face * exp(-clamp(-s2, 0.0, 220.0) * 0.016);
		float cave = smoothstep(0.28, 0.60, knob);
		float foot = smoothstep(0.0, 0.42, h);
		vec3 tone = DUST_LIT * sun_light * lit * 1.75 * mix(0.34, 1.0, foot);
		tone += mix(DUST_DEEP * 0.62, DUST_LIT * air * 0.42, foot) * mix(0.30, 1.0, cave);
		// Sun coming through the thin crown.
		tone += sun_light * DUST_LIT * pow(max(dot(wd, ws), 0.0), 6.0) * smoothstep(0.4, 1.0, h) * 0.5;
		vec2 off = (w.xy - bolt.xy) / vec2(130.0, 95.0);
		tone += vec3(0.95, 0.80, 0.98) * bolt.z * exp(-dot(off, off)) * (0.35 + 1.3 * (1.0 - cave));
		float keep = exp(-dense * stride);
		sum += through * (1.0 - keep) * tone * bright;
		if (seen_at == 0.0) seen_at = t;
		through *= keep;
		t += stride;
	}
	// A grazing look along the face can run out of steps. Close it rather than leave a hole.
	if (spent == steps && t < stop && t < 6900.0) {
		float shut = 1.0 - smoothstep(30.0, 260.0, last);
		shut *= 1.0 - smoothstep(0.35, 0.75, last_h);
		sum += through * shut * mix(DUST_DEEP, DUST_LIT * sun_light, 0.45) * bright;
		through *= 1.0 - shut;
	}
	float a = 1.0 - through;
	// Ground dust running out ahead of the nose, so it never stands on a clean line.
	float reach_low = clamp((wo.z - 60.0) / max(-wd.z, 0.001), 0.0, stop);
	vec3 low = wo + wd * reach_low;
	float skirt = exp(-max(low.y, 0.0) / (10.0 + 26.0 * texture(billow, vec3(low.x / 610.0, age * 0.01, 0.2)).r));
	skirt *= 0.75 * step(0.0, wo.z - 60.0) * step(reach_low, stop - 0.01);
	vec3 low_tone = mix(DUST_DEEP, DUST_LIT * sun_light, 0.42) * bright;
	sum = mix(sum, low_tone, skirt);
	a = mix(a, 1.0, skirt);
	if (seen_at == 0.0) seen_at = reach_low;
	if (a < 0.004) discard;
	vec3 tone = sum / a;
	// Miles of air in front of it.
	tone = mix(tone, air * bright * 1.05, 1.0 - exp(-seen_at / 9000.0));
	ALBEDO = tone;
	ALPHA = smoothstep(0.0, 0.94, a) * shown;
}
