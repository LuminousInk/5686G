shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

// Photographed brush on crossed cards, one atlas cell per plant, lit as a round bush.
uniform sampler2D cards : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float bounce_gain = 3.6;
varying flat vec4 pick;

void vertex() {
	pick = INSTANCE_CUSTOM;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.xz += vec2(0.012, 0.006) * sin(TIME * 1.3 + at.x * 0.3) * (1.0 - UV.y) * (1.0 - UV.y);
	// Seen from the overview the land ends well before the furthest brush does.
	if (CAMERA_POSITION_WORLD.y > 12.0 && distance(at.xz, CAMERA_POSITION_WORLD.xz) > 120.0) { VERTEX *= 0.0; }
	NORMAL = normalize(vec3(VERTEX.x * 1.4, 0.35 + VERTEX.y, VERTEX.z * 1.4));
}

void fragment() {
	vec2 cell = vec2(mod(pick.x, 4.0), floor(pick.x / 4.0));
	vec2 uv = (cell + clamp(UV, vec2(0.004), vec2(0.996))) * vec2(0.25, 0.5);
	vec4 leaf = texture(cards, uv);
	ALPHA = leaf.a;
	// Mip levels thin out twigs, so ask less of them far away.
	ALPHA_SCISSOR_THRESHOLD = mix(0.42, 0.16, smoothstep(15.0, 180.0, -VERTEX.z));
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ALBEDO = leaf.rgb * mix(vec3(0.86, 0.88, 0.80), vec3(1.22, 1.06, 0.82), pick.y);
	ROUGHNESS = 0.95;
	BACKLIGHT = leaf.rgb * 0.35;
	EMISSION = leaf.rgb * 0.018 * bounce_gain;
}
