shader_type spatial;
render_mode cull_disabled;
#include "beds.gdshaderinc"
uniform sampler2D rock : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap;
varying vec3 p;
varying vec3 n;

void vertex() {
	p = VERTEX;
	n = NORMAL;
}

void fragment() {
	vec3 axis = normalize(n);
	vec3 w = pow(abs(axis), vec3(4.));
	w /= max(.001, w.x + w.y + w.z);
	vec2 face = vec2(.79 * p.x - .56 * p.z, p.y);
	vec3 rill = texture(wash, face * vec2(.074, .009)).rgb;
	float fracture = (1. - smoothstep(.10,.63,rill.g)) * (1. - w.y);
	float y = elevation(p) + .16 * rill.r;
	vec3 uv = vec3(p.x, y, p.z) * .129;
	vec3 mineral = texture(rock, uv.xz).rgb * w.y + texture(rock, uv.zy).rgb * w.x + texture(rock, uv.xy).rgb * w.z;
	// Perturb each projection in its own plane. Remove the normal component
	// after blending, avoiding the triangle edges from screen derivatives.
	vec2 top = texture(relief, uv.xz).rg - .5;
	vec2 east = texture(relief, uv.zy).rg - .5;
	vec2 north = texture(relief, uv.xy).rg - .5;
	vec3 slope = vec3(top.x,0.,-top.y) * w.y + vec3(0.,-east.y,east.x) * w.x + vec3(north.x,-north.y,0.) * w.z;
	slope -= axis * dot(axis,slope);
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * slope * 1.64);
	float horizontal = max(smoothstep(.58,.94,axis.y), 1. - smoothstep(.0,1.,p.y));
	vec3 bed = vec3(.228,.122,.076) * bedding(y);
	vec3 albedo = mix(bed, vec3(.29,.208,.149), horizontal);
	float far = smoothstep(26.,141.,distance(CAMERA_POSITION_WORLD,p));
	float exposure = clamp(UV.x - .19 * UV.y,.29,1.);
	albedo *= (.27 + 1.85 * mineral) * (.61 + .74 * rill.r);
	albedo *= (.43 + .57 * exposure) * (1. - .48 * fracture);
	ALBEDO = albedo * (.92 - .19 * far) * (1. - .29 * atmosphere.z);
	EMISSION = distant_air(far);
	ROUGHNESS = .91;
	AO = exposure;
	SPECULAR = .21;
}
