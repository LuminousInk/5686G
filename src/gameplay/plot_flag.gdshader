shader_type spatial;
render_mode cull_disabled;

uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic;

global uniform vec4 storm;

// The mast edge is held; the free edge moves most.
void vertex() {
	float loose = 1.0 - UV.x;
	float swing = sin(TIME * 2.3 + loose * 5.0 + NODE_POSITION_WORLD.x) * .13 * loose;
	// A hard wind flattens the droop and cracks the free edge.
	swing += storm.y * loose * .16 * sin(TIME * 17.0 - loose * 9.0 + NODE_POSITION_WORLD.z);
	VERTEX.z += swing;
	VERTEX.y -= loose * loose * .09 * (1. - storm.y);
	NORMAL = normalize(vec3(cos(TIME * 2.3 + loose * 5.0 + NODE_POSITION_WORLD.x) * .3 * loose, 0.0, 1.0));
}

void fragment() {
	ALBEDO = texture(art, FRONT_FACING ? UV : vec2(1.0 - UV.x, UV.y)).rgb * .86;
	ROUGHNESS = .95;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	BACKLIGHT = vec3(.18);
}
