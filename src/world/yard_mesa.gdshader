shader_type spatial;

// Hill Country ground: the yard's own soil under dry grass, and Edwards limestone wherever the land is too steep
// to hold either. The stone is a photographed layered cliff, cream where fresh and grey where the rain has had it.
#include "res://world/yard_ground.gdshaderinc"
uniform sampler2D cliff : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cliff_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float bounce_gain = 3.6;
varying vec3 at;
varying vec3 out_way;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_way = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 way = normalize(out_way);
	vec2 share = pow(abs(way.xz) + 0.001, vec2(6.0));
	share /= share.x + share.y;
	vec3 rock = texture(cliff, at.zy * vec2(0.11, 0.16)).rgb * share.x + texture(cliff, at.xy * vec2(0.11, 0.16)).rgb * share.y;
	float grain = dot(rock, vec3(0.333));
	float broad = ground_drift(at.xz * 0.05 + 3.0);
	vec3 stone = mix(vec3(0.47, 0.42, 0.33), vec3(0.68, 0.59, 0.43), smoothstep(0.35, 0.65, broad)) * (0.38 + 2.6 * grain);
	stone = mix(stone, stone * vec3(1.05, 0.80, 0.55), smoothstep(0.55, 0.72, ground_noise(vec2(at.x + at.z, at.y * 5.0) * 0.12)) * 0.5);

	vec3 color;
	vec3 relief;
	vec3 data;
	yard_ground(at.xz, distance(CAMERA_POSITION_WORLD, at), color, relief, data);
	// Cured grass, thick on the gentle ground, worn to pale rubble below the shelves.
	float grass = smoothstep(0.34, 0.60, ground_drift(at.xz * 0.11 + 8.0)) * smoothstep(0.80, 0.94, way.y);
	color = mix(color, vec3(0.30, 0.235, 0.098) * (0.65 + 0.9 * ground_drift(at.xz * 1.9)), grass * 0.75 * COLOR.r);
	float rubble = smoothstep(0.90, 0.80, way.y) * smoothstep(0.42, 0.62, ground_noise(at.xz * 0.8) * 0.6 + grain);
	color = mix(color, stone * 0.85, rubble * 0.7);

	float bare = smoothstep(0.79, 0.64, way.y + (grain - 0.22) * 0.5 + (ground_noise(at.xz * 0.5) - 0.5) * 0.12);
	ALBEDO = mix(color, stone, bare);
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	EMISSION = ALBEDO * 0.02 * bounce_gain;

	float fade = 1.0 - smoothstep(60.0, 260.0, -VERTEX.z);
	vec3 bump_x = texture(cliff_normal, at.zy * vec2(0.11, 0.16)).xyz * 2.0 - 1.0;
	vec3 bump_z = texture(cliff_normal, at.xy * vec2(0.11, 0.16)).xyz * 2.0 - 1.0;
	vec3 lean = vec3(0.0, bump_x.y, bump_x.x) * share.x + vec3(bump_z.x, bump_z.y, 0.0) * share.y;
	vec3 soft = vec3(relief.x * 2.0 - 1.0, 0.0, 1.0 - relief.y * 2.0);
	way = normalize(way + (lean * 1.3 * bare + soft * 0.7 * (1.0 - bare)) * mix(0.3, 1.0, fade));
	NORMAL = normalize((VIEW_MATRIX * vec4(way, 0.0)).xyz);
}
