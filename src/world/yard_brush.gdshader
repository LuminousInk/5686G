shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;

// A light steady wind, stronger toward the tips.
void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * 1.7 + at.x * 0.35 + at.z * 0.22) * 0.6 + sin(TIME * 4.3 + at.x * 1.9) * 0.25;
	VERTEX.xz += vec2(0.030, 0.014) * gust * UV.y * UV.y;
	COLOR.rgb *= 0.78 + 0.44 * fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.99, 78.23))) * 437.58);
}

void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2));
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.6));
}
