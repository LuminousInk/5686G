shader_type spatial;
render_mode unshaded, blend_mix, shadows_disabled, depth_draw_never, cull_disabled;
varying float strength;
void vertex() {
	float n = float(INSTANCE_ID);
	float t = fract(TIME * .145 + n * .15633);
	float h = t * 2.5;
	float seed = n * 2.39;
	float size = .25 + .76*t + .1*sin(4.3*t+seed);
	vec3 p = vec3(sin(seed+t*3.)*.12 - h*h*.12,.49+h,cos(seed-t*2.)*.13);
	VERTEX = p + (inverse(mat3(MODELVIEW_MATRIX)) * VERTEX) * size;
	strength = .093 * smoothstep(.0,.21,t) * (1.-smoothstep(.25,1.,t));
}
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(.42,.35,.27);
	ALPHA = strength * (1.0-smoothstep(.06,1.0,d));
}
