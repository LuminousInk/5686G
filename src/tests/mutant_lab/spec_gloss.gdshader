shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;

// Opaque, double-sided KHR_materials_pbrSpecularGlossiness preview.
// source_color decodes RGB from sRGB. Its alpha channel stays linear.
uniform sampler2D diffuse_map : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D reflection_map : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D emission_map : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 diffuse_factor = vec3(1.0);
uniform vec3 specular_factor = vec3(1.0);
uniform vec3 emission_factor = vec3(0.0);
uniform float gloss = 1.0;
uniform float normal_scale = 1.0;

void fragment() {
	vec3 diffuse = texture(diffuse_map, UV).rgb * diffuse_factor;
	vec4 sg = texture(reflection_map, UV);
	vec3 f0 = sg.rgb * specular_factor;
	ALBEDO = diffuse * (1.0 - max(f0.r, max(f0.g, f0.b)));
	ROUGHNESS = 1.0 - sg.a * gloss;
	// Forward+ has one dielectric control, F0 = 0.16 * SPECULAR^2.
	// Preserve linear luminance in range, without inventing metal.
	float luminance = dot(f0, vec3(0.2126, 0.7152, 0.0722));
	SPECULAR = sqrt(clamp(luminance / 0.16, 0.0, 1.0));
	vec3 n = texture(normal_map, UV).rgb * 2.0 - 1.0;
	n.xy *= normal_scale;
	NORMAL_MAP = n * inversesqrt(max(dot(n, n), 0.000001)) * 0.5 + 0.5;
	EMISSION = texture(emission_map, UV).rgb * emission_factor;
}
