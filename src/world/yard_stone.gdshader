shader_type spatial;

// Red beds and caliche in level layers, with dust lying wherever the slope lets it.
uniform sampler2D rock : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 at;
varying vec3 out_way;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_way = NORMAL;
}

vec3 wrap(sampler2D map, float scale) {
	vec3 w = pow(abs(normalize(out_way)), vec3(4.0));
	w /= w.x + w.y + w.z;
	return texture(map, at.zy * scale).rgb * w.x + texture(map, at.xz * scale).rgb * w.y + texture(map, at.xy * scale).rgb * w.z;
}

float band(float y, float middle, float wide) {
	return smoothstep(middle - wide, middle - wide * 0.7, y) * (1.0 - smoothstep(middle + wide * 0.7, middle + wide, y));
}

void fragment() {
	vec3 grain = wrap(rock, 0.11);
	float broad = dot(wrap(rock, 0.021), vec3(0.333));
	float tone = dot(grain, vec3(0.333));
	float y = at.y + (broad - 0.4) * 1.6 + 0.35 * sin(at.x * 0.13) + 0.3 * sin(at.z * 0.17);
	vec3 stone = mix(vec3(0.30, 0.135, 0.075), vec3(0.42, 0.225, 0.125), 0.5 + 0.5 * sin(y * 2.1));
	float pale = band(fract(y / 6.1) * 6.1, 2.2, 0.55) + band(fract(y / 9.7) * 9.7, 6.4, 0.32);
	stone = mix(stone, vec3(0.60, 0.46, 0.31), clamp(pale, 0.0, 1.0) * 0.75);
	stone *= mix(0.55, 1.0, smoothstep(0.0, 0.12, abs(fract(y * 0.83) - 0.5)));
	stone *= 0.45 + 1.5 * tone;
	// Rain streaks darken the walls.
	float streak = texture(rock, vec2((at.x + at.z) * 0.09, at.y * 0.012)).g;
	stone *= mix(0.72, 1.12, smoothstep(0.2, 0.6, streak));
	vec3 dust = mix(vec3(0.50, 0.36, 0.22), vec3(0.62, 0.47, 0.31), broad) * (0.62 + 0.9 * dot(wrap(soil, 0.16), vec3(0.333)));
	float flat_top = smoothstep(0.52, 0.84, normalize(out_way).y + (tone - 0.4) * 0.35);
	ALBEDO = mix(stone, dust, max(flat_top, 1.0 - smoothstep(-0.3, 1.1, at.y)));
	ROUGHNESS = 0.94;
	SPECULAR = 0.2;
}
