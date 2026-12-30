shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
uniform float opacity = 0.5;
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(0.008, 0.006, 0.005);
	ALPHA = opacity * (1.0 - smoothstep(0.12, 0.97, d));
}
