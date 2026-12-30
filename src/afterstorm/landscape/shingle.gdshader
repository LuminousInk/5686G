shader_type spatial;
render_mode cull_disabled;
uniform float wet;
varying vec3 granite;
void vertex() {
	float fleck = fract(dot(MODEL_MATRIX[3].xz, vec2(.814, .339)));
	granite = mix(vec3(.135, .109, .078), vec3(.396, .335, .259), fleck);
	granite *= .43 + .57 * smoothstep(.0, .19, VERTEX.y);
}
void fragment() {
	NORMAL = normalize(mix(NORMAL, mat3(VIEW_MATRIX) * vec3(.0, 1., .0), .23));
	ALBEDO = granite * (1. - .34 * wet);
	ROUGHNESS = .86 - .58 * wet;
}
