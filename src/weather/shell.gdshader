shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never, blend_mix, cull_disabled;

// The same front as one bent sheet, for the low picture setting: a few lookups a pixel instead of a march.
#include "res://weather/wall.gdshaderinc"
uniform float shown = 1.0;
varying vec3 at;
varying float up;

vec3 place(float across, float v) {
	float high = max(rise(across), 1.0);
	float y = v * high;
	float reach = 60.0 + 230.0 * smoothstep(0.0, 0.45, v);
	vec3 w = vec3(across, y, 0.0);
	w.z = -form(w);
	w.z += (lobes(w, 0.0) - 0.42) * reach * build;
	return w;
}

void vertex() {
	up = UV.y * 1.22;
	at = place((UV.x - 0.5) * 9000.0, up);
	vec2 side = vec2(-heading.y, heading.x);
	vec2 flat_at = side * at.x + heading * (at.z + front);
	vec3 seat = vec3(flat_at.x, at.y, flat_at.y);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(seat, 1.0);
	VERTEX = seat;
}

void fragment() {
	float h = clamp(up, 0.0, 1.0);
	vec3 ws = vec3(dot(sun.xz, vec2(-heading.y, heading.x)), sun.y, dot(sun.xz, heading));
	float knob = lobes(at, 1.0);
	float tip = lobes(at + ws * 24.0, 1.0);
	float reach = 60.0 + 230.0 * smoothstep(0.0, 0.45, h);
	float face = clamp((knob - tip) * reach / 24.0 * 0.40 + 0.66, 0.2, 1.1);
	float cave = smoothstep(0.28, 0.60, knob);
	float foot = smoothstep(0.0, 0.42, h);
	vec3 tone = DUST_LIT * sun_light * face * mix(0.55, 1.0, cave) * 1.2 * mix(0.34, 1.0, foot);
	tone += mix(DUST_DEEP * 0.62, DUST_LIT * air * 0.42, foot) * mix(0.30, 1.0, cave);
	vec2 off = (at.xy - bolt.xy) / vec2(130.0, 95.0);
	tone += vec3(0.95, 0.80, 0.98) * bolt.z * exp(-dot(off, off)) * (0.35 + 1.3 * (1.0 - cave));
	float away = length(VERTEX);
	ALBEDO = mix(tone * bright, air * bright, 1.0 - exp(-away / 9000.0));
	ALPHA = smoothstep(0.0, 0.16, knob * 0.42 + 1.04 - up) * smoothstep(0.0, 0.03, UV.x) * smoothstep(1.0, 0.97, UV.x) * shown;
}
