shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

float thread(vec2 p) {
	return fract(sin(dot(floor(p), vec2(78.127, 219.46))) * 2399.81);
}

void fragment() {
	vec2 uv = UV;
	float grain = thread(uv * vec2(400.0, 310.0));
	vec2 bias = uv * vec2(23.0, 13.0);
	float dust = thread(bias) * 0.12;
	float pleat = 0.5 + 0.5 * sin(40. * uv.y + 2.5 * sin(17. * uv.x + uv.y * 6.));
	float fold = smoothstep(0.0, 0.2, pleat) * 0.27 + 0.73;
	vec3 cloth = vec3(0.142, 0.146, 0.106) * (grain * 0.16 + 0.84 + dust) * fold;
	float seam = 1.0 - smoothstep(0.002, 0.009, abs(fract(uv.x * 4.0) - 0.5));
	ALBEDO = mix(cloth, vec3(0.38, 0.26, 0.16), seam * step(0.3, fract(uv.y * 67.0)));
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}
