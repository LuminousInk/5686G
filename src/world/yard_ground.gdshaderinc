// Yard soil: packed caliche, blown sand, track ballast and what forty years of trucks left in it.
// `marks` is painted once from the track plan: red ballast, green wheel ruts and footpaths, blue oil.
uniform sampler2D dirt_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_orm : filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D marks : filter_linear, repeat_disable;
uniform float marks_span = 128.0;

float ground_hash(vec2 v) {
	vec3 a = fract(v.xyx * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

float ground_noise(vec2 v) {
	vec2 q = floor(v);
	vec2 u = smoothstep(vec2(0.0), vec2(1.0), fract(v));
	return mix(mix(ground_hash(q), ground_hash(q + vec2(1, 0)), u.x),
		mix(ground_hash(q + vec2(0, 1)), ground_hash(q + 1.0), u.x), u.y);
}

float ground_drift(vec2 v) {
	return ground_noise(v) * 0.5 + ground_noise(v * 2.17 + 9.1) * 0.3 + ground_noise(v * 4.9 + 31.7) * 0.2;
}

// A rotated XZ chart has the opposite handedness from the +X/-Z tangent
// plane. Decode, rotate in the common tangent frame, then re-encode XY.
vec3 ground_chart_normal(vec3 encoded, mat2 turn) {
	encoded.rg = (turn * (encoded.rg * 2.0 - 1.0)) * 0.5 + 0.5;
	return encoded;
}

// The relief comes back as an encoded normal for a surface whose tangent is +X and binormal -Z.
void yard_ground(vec2 p, float away, out vec3 color, out vec3 bumps, out vec3 data) {
	mat2 turn = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	vec2 near_uv = p / 2.6;
	vec2 wide_uv = turn * p / 6.7;
	float broad = ground_drift(p * 0.045 + 3.0);
	float patchy = ground_drift(p * 0.21 + 17.0);
	float swap = smoothstep(0.40, 0.60, ground_noise(p * 0.37 + 5.0));
	vec4 fine = texture(dirt_color, near_uv);
	vec4 coarse = texture(dirt_color, wide_uv);
	float far = smoothstep(9.0, 42.0, away);
	vec4 packed = mix(mix(fine, coarse, swap * 0.55), coarse, far * 0.6);
	vec4 loose = mix(texture(sand_color, p / 2.1), texture(sand_color, turn * p / 5.3), 0.35 + 0.4 * far);
	vec3 wide_bump = ground_chart_normal(texture(dirt_normal, wide_uv).rgb, turn);
	vec3 dirt_bump = mix(texture(dirt_normal, near_uv).rgb, wide_bump, swap * 0.4);
	vec3 loose_bump = texture(sand_normal, p / 2.1).rgb;

	vec2 at = p / marks_span + 0.5;
	vec4 mark = texture(marks, at);
	vec2 inside = step(vec2(0.004), at) * step(at, vec2(0.996));
	mark *= inside.x * inside.y;

	// Loose sand settles where the packed ground is low and nobody drives.
	float sand = smoothstep(0.47, 0.66, broad * 0.62 + patchy * 0.46 - (packed.a - 0.5) * 0.22 - mark.g * 0.30);
	color = mix(packed.rgb, loose.rgb * 0.80, sand);
	bumps = mix(dirt_bump, loose_bump, sand);
	data = texture(dirt_orm, near_uv).rgb;
	data = vec3(mix(data.r, 1.0, sand * 0.6), mix(data.g, 0.93, 0.55), 0.0);
	// Broad damp, bleached and trodden areas, so no two square metres repeat.
	color *= 0.70 + 0.62 * ground_drift(p * 0.083 + 41.0);
	color *= 0.90 + 0.20 * ground_noise(p * 1.7 + 2.0);
	color = mix(color, color * vec3(0.74, 0.70, 0.68), smoothstep(0.56, 0.74, ground_drift(p * 0.13 + 77.0)) * 0.7);

	// Out past the last road the made ground gives way to the darker clay and grass of the wild county.
	float rim = max(abs(p.x), abs(p.y));
	float wild = smoothstep(50.0, 86.0, rim + 22.0 * (broad - 0.5));
	color = mix(color, color * vec3(0.66, 0.58, 0.50), wild);
	color = mix(color, vec3(0.27, 0.215, 0.098) * (0.6 + packed.a), wild * smoothstep(0.36, 0.58, ground_drift(p * 0.06 + 13.0)) * 0.8);

	// Wheels polish the crown pale and leave darker, broken edges.
	float edge = mark.g * (1.0 - mark.g) * 4.0;
	color = mix(color, packed.rgb * vec3(1.10, 1.07, 1.02), mark.g * 0.55);
	color *= 1.0 - 0.26 * edge * (0.5 + 0.5 * patchy);
	float texel = 1.0 / float(textureSize(marks, 0).x);
	vec2 dip = vec2(texture(marks, at + vec2(texel, 0.0)).g - texture(marks, at - vec2(texel, 0.0)).g,
		texture(marks, at + vec2(0.0, texel)).g - texture(marks, at - vec2(0.0, texel)).g) * inside.x * inside.y;
	bumps.xy += vec2(dip.x, -dip.y) * 0.34 * (1.0 - far);

	// Crushed crushed, brown with brake dust, thinning into the packed at its shoulder.
	vec4 crushed = texture(stone_color, p / 1.35);
	float bed = smoothstep(0.33, 0.66, mark.r + (crushed.a - 0.55) * 0.42 - sand * 0.16);
	vec3 rusty = crushed.rgb * mix(vec3(1.0), vec3(1.10, 0.84, 0.66), smoothstep(0.55, 1.0, mark.r) * 0.7);
	color = mix(color, rusty * (0.80 + 0.45 * patchy), bed);
	bumps = mix(bumps, texture(stone_normal, p / 1.35).rgb, bed);
	data.r *= mix(1.0, 0.45 + 0.55 * crushed.a, bed);

	// Iron in the soil: everything loose here is the colour of a paper bag.
	color *= vec3(1.08, 0.91, 0.66);

	// Dry dirt never gets as bright as paper: the palest patches roll off.
	float pale = dot(color, vec3(0.2126, 0.7152, 0.0722));
	// The sun is strong enough that anything above a fifth burns out, so the curve levels off just below it.
	float over = max(pale - 0.11, 0.0);
	color *= (min(pale, 0.11) + over / (1.0 + over / 0.075)) / max(pale, 0.001);

	color = mix(vec3(dot(color, vec3(0.2126, 0.7152, 0.0722))), color, 0.80);

	// Old oil soaks in: dark in the middle, a brown halo round it.
	float oil = smoothstep(0.18, 0.85, mark.b * (0.55 + 0.9 * patchy) + (0.5 - packed.a) * 0.12);
	color *= mix(vec3(1.0), vec3(0.23, 0.20, 0.17), oil * 0.85);
	data.g = mix(data.g, 0.55, oil * 0.6);
}
