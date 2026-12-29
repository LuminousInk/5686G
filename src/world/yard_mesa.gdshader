shader_type spatial;

// Edwards limestone: a photographed layered cliff on the ledges, cream where it is fresh and grey where the rain
// has had it, with dry grass and thin soil wherever the slope lets them lie.
uniform sampler2D cliff : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cliff_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float chalk = 0.0;
varying vec3 at;
varying vec3 out_way;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_way = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float hash(float n) {
	return fract(sin(n * 91.17) * 4371.3);
}

void fragment() {
	vec3 way = normalize(out_way);
	vec2 share = pow(abs(way.xz), vec2(9.0));
	share /= share.x + share.y + 0.0001;
	vec3 near_x = texture(cliff, at.zy * 0.085).rgb;
	vec3 near_z = texture(cliff, at.xy * 0.085).rgb;
	vec3 wide_x = texture(cliff, at.zy * 0.023 + 0.37).rgb;
	vec3 wide_z = texture(cliff, at.xy * 0.023 + 0.37).rgb;
	vec3 rock = near_x * share.x + near_z * share.y;
	vec3 mass = wide_x * share.x + wide_z * share.y;
	float grain = dot(rock, vec3(0.333));
	float bulk = dot(mass, vec3(0.333));

	// Beds run level across the whole valley, warped a little by the photograph.
	float y = at.y + (bulk - 0.2) * 2.4 + 0.5 * sin(at.x * 0.021) + 0.4 * sin(at.z * 0.027);
	float bed = floor(y / 1.9);
	float tone = mix(hash(bed), hash(bed + 1.0), smoothstep(0.82, 1.0, fract(y / 1.9)));
	vec3 sand = mix(vec3(0.56, 0.47, 0.33), vec3(0.74, 0.65, 0.48), tone);
	// Iron seams, and marl between the hard beds.
	sand = mix(sand, vec3(0.55, 0.37, 0.19), smoothstep(0.80, 0.92, hash(floor(y / 3.1) + 7.0)) * 0.6);
	vec3 stone = sand * (0.42 + 2.1 * grain + 0.9 * bulk);
	stone = mix(stone, vec3(grain * 1.7), 0.18);
	// Rain has streaked the faces grey.
	float curtain = texture(cliff, vec2((at.x * share.y + at.z * share.x) * 0.05, at.y * 0.006)).g;
	stone = mix(stone * vec3(0.62, 0.63, 0.64), stone, smoothstep(0.06, 0.24, curtain));

	vec3 wash = texture(soil, at.xz * 0.16).rgb * 0.6 + texture(soil, at.xz * 0.037).rgb * 0.4;
	float ground = dot(wash, vec3(0.333));
	float tufts = texture(soil, at.xz * 0.41).g;
	vec3 dust = mix(vec3(0.46, 0.37, 0.23), vec3(0.33, 0.265, 0.115), smoothstep(0.14, 0.40, ground + 0.35 * tufts)) * (0.55 + 1.1 * ground);
	dust = mix(dust, vec3(0.47, 0.38, 0.25) * (0.6 + ground), chalk * 0.8);
	float lying = smoothstep(0.42, 0.72, way.y + (grain - 0.22) * 0.6);
	stone *= mix(1.0, 0.72, chalk);
	ALBEDO = mix(stone, dust, lying);
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;

	float fade = 1.0 - smoothstep(60.0, 240.0, -VERTEX.z);
	vec3 bump_x = texture(cliff_normal, at.zy * 0.085).xyz * 2.0 - 1.0;
	vec3 bump_z = texture(cliff_normal, at.xy * 0.085).xyz * 2.0 - 1.0;
	vec3 lean = vec3(0.0, bump_x.y, bump_x.x) * share.x + vec3(bump_z.x, bump_z.y, 0.0) * share.y;
	way = normalize(way + lean * 1.1 * (1.0 - lying) * mix(0.35, 1.0, fade));
	NORMAL = normalize((VIEW_MATRIX * vec4(FRONT_FACING ? way : -way, 0.0)).xyz);
}
