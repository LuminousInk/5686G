shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, depth_draw_never, blend_mix;

// Laid over the yard's painted sky: brown while the dust is overhead, then the rinsed evening behind it.
uniform float murk = 0.0;
uniform float washed = 0.0;
uniform vec3 tint : source_color = vec3(0.4, 0.22, 0.1);
uniform vec3 copper : source_color = vec3(0.9, 0.42, 0.13);
uniform vec3 sun = vec3(0.0, 0.4, 1.0);
uniform float disc = 0.0;
uniform vec2 heading = vec2(0.0, -1.0);
varying vec3 way;

void vertex() {
	way = VERTEX;
	POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * VERTEX, 1.0);
	POSITION.z = POSITION.w * mix(CLIP_SPACE_FAR, 1.0, 0.00000055);
}

void fragment() {
	vec3 d = normalize(way);
	float up = max(d.y, 0.0);
	float toward = max(dot(d, normalize(sun)), 0.0);
	// A coin of a sun in brown glass, for as long as it lasts.
	vec3 dirt = tint + copper * disc * (0.30 * pow(toward, 6.0) + 0.9 * pow(toward, 120.0) + 3.0 * smoothstep(0.9993, 0.9997, toward));
	vec3 clean = mix(vec3(0.95, 0.62, 0.34), vec3(0.42, 0.55, 0.66), smoothstep(0.0, 0.26, up));
	clean = mix(clean, vec3(0.075, 0.17, 0.33), smoothstep(0.10, 0.80, up));
	clean += vec3(1.0, 0.62, 0.28) * (0.45 * pow(toward, 4.0) + 1.8 * pow(toward, 110.0));
	// The back of the wall, going away over somebody else.
	float gone = max(dot(normalize(d.xz + vec2(0.0001)), heading), 0.0);
	float crest = 0.17 + 0.03 * sin(d.x * 19.0) + 0.02 * sin(d.x * 47.0);
	clean = mix(clean, vec3(0.50, 0.29, 0.155), 0.85 * smoothstep(0.35, 0.75, gone) * (1.0 - smoothstep(0.02, crest, up)));
	float brown = murk;
	ALBEDO = mix(clean, dirt, brown / max(brown + washed * (1.0 - brown), 0.001));
	ALPHA = 1.0 - (1.0 - murk) * (1.0 - washed);
}
