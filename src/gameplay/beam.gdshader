shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform vec3 from;
uniform vec3 finish;
uniform float fade = 1.;
uniform float wide = .019;
varying float distance_from_port;

void vertex() {
	vec3 a = (VIEW_MATRIX * vec4(from,1.)).xyz;
	vec3 b = (VIEW_MATRIX * vec4(finish,1.)).xyz;
	if (a.z>-.04 && b.z<-.04) { a=mix(a,b,(-.04-a.z)/(b.z-a.z)); }
	if (b.z>-.04 && a.z<-.04) { b=mix(a,b,(-.04-a.z)/(b.z-a.z)); }
	vec3 at = mix(a,b,UV.y);
	vec3 side = cross(b-a,at);
	side = length(side)>.00001 ? normalize(side) : vec3(1.,0.,0.);
	float pixel = -at.z * 2. / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	VERTEX = at + side * (UV.x-.5) * max(wide,pixel*5.);
	distance_from_port = length(at-a);
}

void fragment() {
	float offset = abs(UV.x-.5)*2.;
	float core = exp(-offset*offset*26.);
	float air = exp(-offset*offset*4.7);
	// A narrow white centre and light scattered toward the eye by dust.
	float hot = fade*fade;
	float scatter = .73+.15*sin(distance_from_port*6.)+.12*cos(distance_from_port*2.);
	float energy = hot*(.23+.77*exp(-.18*distance_from_port));
	ALBEDO = (vec3(4.,1.51,.74)*core + vec3(2.5,.15,.021)*air*scatter)*energy;
	ALPHA = clamp(air+.73*core,0.,1.);
}
