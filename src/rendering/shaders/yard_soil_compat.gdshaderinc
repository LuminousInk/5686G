// Original drift/county soil material, same source map functions.
#include "res://rendering/shaders/roundhouse_compat_ground_arrays.gdshaderinc"
// The yard's soil for anything laid on top of the baked apron: berms, drifts, siding beds.
#include "res://rendering/shaders/yard_ground_compat.gdshaderinc"
uniform float bounce_gain = 3.6;
uniform float wash = 0.030;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = normalize(vec3(1.0, 0.0, 0.0) - NORMAL * NORMAL.x);
	BINORMAL = normalize(cross(NORMAL, TANGENT));
}

void fragment() {
	vec3 color;
	vec3 relief;
	vec3 data;
	yard_ground(at.xz, distance(CAMERA_POSITION_WORLD, at), color, relief, data);
	ALBEDO = color;
	ROUGHNESS = data.g;
	SPECULAR = 0.25;
	AO = data.r;
	NORMAL_MAP = relief;
	NORMAL_MAP_DEPTH = 0.95;
	EMISSION = color * wash * bounce_gain;
}
