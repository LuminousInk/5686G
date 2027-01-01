// Exact array groups. Each group has original matching dimensions/format/mip chain.
// Compatibility-only common anisotropic mip filter preserves map data; verify visible filtering.
#ifndef LS_SOIL_ONLY
uniform ivec2 ls_ref_pigment;
#endif
#ifndef LS_SOIL_ONLY
uniform ivec2 ls_ref_soil;
#endif
uniform ivec2 ls_ref_dirt_color;
uniform ivec2 ls_ref_sand_color;
uniform ivec2 ls_ref_stone_color;
#ifndef LS_SOIL_ONLY
uniform ivec2 ls_ref_relief;
#endif
#ifndef LS_SOIL_ONLY
uniform ivec2 ls_ref_soil_normal;
#endif
uniform ivec2 ls_ref_dirt_normal;
uniform ivec2 ls_ref_sand_normal;
uniform ivec2 ls_ref_stone_normal;
#ifndef LS_SOIL_ONLY
uniform ivec2 ls_ref_orm;
#endif
#ifndef LS_SOIL_ONLY
uniform ivec2 ls_ref_soil_orm;
#endif
uniform ivec2 ls_ref_dirt_orm;
uniform sampler2DArray ls_color_0 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
#if LS_COLOR_GROUPS > 1
uniform sampler2DArray ls_color_1 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
#endif
#if LS_COLOR_GROUPS > 2
uniform sampler2DArray ls_color_2 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
#endif
#if LS_COLOR_GROUPS > 3
uniform sampler2DArray ls_color_3 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
#endif
vec4 ls_sample_color(ivec2 layer_ref, vec2 st) {
	vec3 sample_at = vec3(st,float(layer_ref.y));
#if LS_COLOR_GROUPS > 3
	if (layer_ref.x == 3) { return texture(ls_color_3, sample_at); }
#endif
#if LS_COLOR_GROUPS > 2
	if (layer_ref.x == 2) { return texture(ls_color_2, sample_at); }
#endif
#if LS_COLOR_GROUPS > 1
	if (layer_ref.x == 1) { return texture(ls_color_1, sample_at); }
#endif
	return texture(ls_color_0, sample_at);
}
uniform sampler2DArray ls_normal_0 : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
#if LS_NORMAL_GROUPS > 1
uniform sampler2DArray ls_normal_1 : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
#endif
#if LS_NORMAL_GROUPS > 2
uniform sampler2DArray ls_normal_2 : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
#endif
#if LS_NORMAL_GROUPS > 3
uniform sampler2DArray ls_normal_3 : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
#endif
vec4 ls_sample_normal(ivec2 layer_ref, vec2 st) {
	vec3 sample_at = vec3(st,float(layer_ref.y));
#if LS_NORMAL_GROUPS > 3
	if (layer_ref.x == 3) { return texture(ls_normal_3, sample_at); }
#endif
#if LS_NORMAL_GROUPS > 2
	if (layer_ref.x == 2) { return texture(ls_normal_2, sample_at); }
#endif
#if LS_NORMAL_GROUPS > 1
	if (layer_ref.x == 1) { return texture(ls_normal_1, sample_at); }
#endif
	return texture(ls_normal_0, sample_at);
}
#if LS_DATA_GROUPS == 0
// Exact linear layers share the normal arrays. ORM is read as raw data.
vec4 ls_sample_data(ivec2 layer_ref, vec2 st) {
	return ls_sample_normal(layer_ref, st);
}
#else
uniform sampler2DArray ls_data_0 : filter_linear_mipmap_anisotropic, repeat_enable;
#if LS_DATA_GROUPS > 1
uniform sampler2DArray ls_data_1 : filter_linear_mipmap_anisotropic, repeat_enable;
#endif
#if LS_DATA_GROUPS > 2
uniform sampler2DArray ls_data_2 : filter_linear_mipmap_anisotropic, repeat_enable;
#endif
#if LS_DATA_GROUPS > 3
uniform sampler2DArray ls_data_3 : filter_linear_mipmap_anisotropic, repeat_enable;
#endif
vec4 ls_sample_data(ivec2 layer_ref, vec2 st) {
	vec3 sample_at = vec3(st,float(layer_ref.y));
#if LS_DATA_GROUPS > 3
	if (layer_ref.x == 3) { return texture(ls_data_3, sample_at); }
#endif
#if LS_DATA_GROUPS > 2
	if (layer_ref.x == 2) { return texture(ls_data_2, sample_at); }
#endif
#if LS_DATA_GROUPS > 1
	if (layer_ref.x == 1) { return texture(ls_data_1, sample_at); }
#endif
	return texture(ls_data_0, sample_at);
}
#endif
