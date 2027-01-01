shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

// Photographed brush on crossed cards, one atlas cell per plant, lit as a round bush.
uniform sampler2D cards : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float bounce_gain = 3.6;
varying flat vec4 pick;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
// Testable quality switches. Existing Compatibility/Mobile source path is unchanged.
uniform bool leaf_edge_detail = false;
uniform bool leaf_light_detail = false;
#endif

void vertex() {
	pick = INSTANCE_CUSTOM;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.xz += vec2(0.012, 0.006) * sin(TIME * 1.3 + at.x * 0.3) * (1.0 - UV.y) * (1.0 - UV.y);
	NORMAL = normalize(vec3(VERTEX.x * 1.4, 0.35 + VERTEX.y, VERTEX.z * 1.4));
}

void fragment() {
	vec2 cell = vec2(mod(pick.x, 4.0), floor(pick.x / 4.0));
	vec2 uv = (cell + clamp(UV, vec2(0.004), vec2(0.996))) * vec2(0.25, 0.5);
	vec4 leaf;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	if (leaf_edge_detail) {
		// Atlas cells are isolated at the chosen mip, not assumed padded at all
		// distances. Keep the near inset and clamp only edge coordinates.
		vec2 atlas_size = vec2(textureSize(cards, 0));
		vec2 cell_size = atlas_size * vec2(0.25, 0.5);
		vec2 dx = dFdx(UV) * cell_size;
		vec2 dy = dFdy(UV) * cell_size;
		float max_lod = max(0.0, floor(log2(min(cell_size.x, cell_size.y))) - 2.0);
		float lod = clamp(log2(max(1.0, max(length(dx), length(dy)))), 0.0, max_lod);
		vec2 inset = max(vec2(0.004), exp2(ceil(lod)) / cell_size);
		vec2 guarded_uv = (cell + clamp(UV, inset, vec2(1.0)-inset)) * vec2(0.25,0.5);
		leaf = textureLod(cards, guarded_uv, lod);
	} else {
		leaf = texture(cards, uv);
	}
#else
	leaf = texture(cards, uv);
#endif
	ALPHA = leaf.a;
	// Mip levels thin out twigs, so ask less of them far away.
	ALPHA_SCISSOR_THRESHOLD = mix(0.42, 0.16, smoothstep(15.0, 180.0, -VERTEX.z));
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ALBEDO = leaf.rgb * mix(vec3(0.86, 0.88, 0.80), vec3(1.22, 1.06, 0.82), pick.y);
	ROUGHNESS = 0.95;
	BACKLIGHT = leaf.rgb * 0.35;
	EMISSION = leaf.rgb * 0.018 * bounce_gain;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	if (leaf_light_detail) {
		// Alpha is silhouette coverage, not measured physical thickness.
		// Brighter source pigment and fine covered edges suggest thinner tissue;
		// approximate diffuse transmission through existing shaded BACKLIGHT.
		// Reduce constant glow, rather than inventing light at night.
		float thin = mix(1.0-smoothstep(0.42,0.95,leaf.a), smoothstep(0.10,0.50,dot(leaf.rgb,vec3(0.2126,0.7152,0.0722))), 0.5);
		BACKLIGHT = leaf.rgb * mix(0.18,0.38,thin);
		EMISSION *= 0.35;
	}
#endif
}
