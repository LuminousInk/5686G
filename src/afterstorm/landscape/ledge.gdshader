shader_type spatial;
render_mode cull_disabled;
#include "beds.gdshaderinc"
uniform sampler2D rock : source_color, repeat_disable, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, repeat_disable, filter_linear_mipmap;
uniform sampler2D arm : repeat_disable, filter_linear_mipmap;
varying vec3 point;
varying float cut;
varying vec3 face_axis;
varying float seam_loss;

void vertex() {
	// Roll the open edges of the captured face back into the talus. The
	// local cut is asymmetric around X = .31 and stands 4.11 m tall.
	float side = smoothstep(1.39,2.37,abs(VERTEX.x - .31));
	float shoulder = smoothstep(3.33,4.08,VERTEX.y);
	float foot = 1. - smoothstep(.0,.53,VERTEX.y);
	VERTEX.z -= 1.47 * side + .64 * shoulder + .53 * foot;
	seam_loss = 1. - .31 * max(side,max(shoulder,foot));
	point = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	face_axis = normalize(MODEL_MATRIX[2].xyz + vec3(0., .09, 0.));
	cut = fract(dot(MODEL_MATRIX[3].xz, vec2(.083,.192)));
}

void fragment() {
	vec3 texture_color = texture(rock,UV).rgb;
	vec2 pattern = texture(arm,UV).rg;
	float range = smoothstep(26.,141.,distance(CAMERA_POSITION_WORLD,point));
	vec3 earth = mix(vec3(.85,.58,.45), vec3(1.07,.74,.64), cut);
	float contact = seam_loss * (.61 + .39 * pattern.r);
	vec3 sediment = vec3(.168,.084,.048);
	vec3 mineral = mix(sediment, texture_color * earth, .82 * seam_loss);
	vec3 axis = normalize(mat3(VIEW_MATRIX) * face_axis);
	NORMAL = normalize(mix(axis, NORMAL, .78 * seam_loss));
	ALBEDO = mineral * bedding(elevation(point)) * contact * (1. - .31 * atmosphere.z);
	ROUGHNESS = max(.66, pattern.g);
	AO = pattern.r;
	NORMAL_MAP = texture(relief,UV).rgb;
	EMISSION = distant_air(range);
	SPECULAR = .22;
}
