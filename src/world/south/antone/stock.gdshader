shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Each triangle uses the original repeatable UVs. The second set records
// the material layer and the optional matched normal/roughness pair.
uniform sampler2DArray maps : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray data_maps : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray extra_maps : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray extra_data : filter_linear_mipmap, repeat_enable;
varying flat vec2 layer;

vec3 linear_sample(float id, vec2 st) {
	if (id >= 256.) {
		return texture(extra_data, vec3(st, id-256.)).rgb;
	}
	return texture(data_maps, vec3(st, id)).rgb;
}

void vertex() {
	layer = UV2;
}

void fragment() {
	vec4 surface = COLOR;
	if (layer.x >= 256.) {
		surface *= texture(extra_maps, vec3(UV, layer.x-256.));
	} else if (layer.x >= 0.0) {
		surface *= texture(maps, vec3(UV, layer.x));
	}
	ALBEDO = surface.rgb;
	if (surface.a < .33) { discard; }
	ROUGHNESS = .75;
	// Reconstruct the cotangent basis from the original UVs for the one
	// mapped surface. The export does not contain glTF tangent vectors.
	vec2 du = dFdx(UV);
	vec2 dv = dFdy(UV);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	if (layer.y != -1.) {
		vec3 map = linear_sample(layer.y >= 0. ? layer.y : -layer.y-2., UV) * 2.0 - 1.0;
		vec3 pbr = layer.y >= 0. ? linear_sample(layer.y+1., UV) : vec3(1.);
		vec3 px = cross(dy, NORMAL);
		vec3 py = cross(NORMAL, dx);
		vec3 t = px * du.x + py * dv.x;
		vec3 b = px * du.y + py * dv.y;
		float scale = inversesqrt(max(max(dot(t,t),dot(b,b)),1e-12));
		NORMAL = normalize(NORMAL*map.z + scale*(t*map.x + b*map.y));
		ROUGHNESS *= pbr.g;
	}
}
