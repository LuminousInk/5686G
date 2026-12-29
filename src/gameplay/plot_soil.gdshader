shader_type spatial;
render_mode blend_mix, depth_draw_never;
// Ground that has been worked: dirt turned over, gravel trodden in, wheel ruts to the front, and no straight edge anywhere.
uniform sampler2D soil_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grit_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 half_size;
uniform float own;
uniform float worn;
varying vec2 spot;
varying vec2 world;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	spot = VERTEX.xz;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	vec2 edge = half_size - abs(spot);
	VERTEX.y += smoothstep(.2, 1.6, min(edge.x, edge.y)) * noise(spot * 1.3 + own) * .035;
}

void fragment() {
	// Two scales, turned against each other, picked between by noise: no repeat to find.
	mat2 turn = mat2(vec2(.83, .55), vec2(-.55, .83));
	float patchy = noise(world * .55 + own);
	float fine = noise(world * 2.3 - own);
	vec2 a = world * .43;
	vec2 b = turn * world * .27 + own;
	float pick = smoothstep(.35, .65, patchy * .7 + fine * .3);
	vec3 dirt = mix(texture(soil_c, a).rgb, texture(soil_c, b).rgb, pick);
	vec3 n = mix(texture(soil_n, a).rgb, texture(soil_n, b).rgb, pick);
	vec3 grit = texture(grit_c, turn * world * 1.1).rgb;
	float stones = smoothstep(.50, .72, noise(world * 9.0) * .45 + noise(world * 21.0) * .4 + patchy * .25);
	vec3 ink = dirt * vec3(.72, .64, .56) * (.72 + .42 * fine);
	ink = mix(ink, grit * vec3(.80, .74, .66) * (.6 + .5 * hash(floor(world * 24.0))), stones * (.35 + .4 * worn));
	// Ruts where loads came in, and the damp or oily places.
	float rut = 0.0;
	for (int i = 0; i < 2; i++) {
		float line = spot.x - .5 + (float(i) - .5) * 1.7 + sin(spot.y * .6 + own) * .35;
		rut = max(rut, smoothstep(.26, .05, abs(line)));
	}
	rut *= smoothstep(-half_size.y * .5, half_size.y * .6, spot.y) * worn * (.55 + .45 * fine);
	ink *= 1.0 - rut * .32;
	float damp = smoothstep(.66, .84, noise(world * .8 + own * 2.0) * .8 + fine * .2);
	ink *= 1.0 - damp * .38;
	vec2 edge = half_size - abs(spot);
	float inward = min(min(edge.x, edge.y), length(max(vec2(1.1) - edge, 0.0)) > 0.0 ? 1.1 - length(max(vec2(1.1) - edge, 0.0)) : 9.0);
	float eaten = noise(world * 1.1 + own) * .55 + noise(world * 4.3) * .3;
	ALPHA = smoothstep(.0, .65, inward - eaten * .9) * mix(.8, .95, worn) * (.86 + .14 * stones);
	ALBEDO = ink;
	ROUGHNESS = mix(.97, .7, damp);
	SPECULAR = .25;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = 1.1;
}
