shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

uniform float opacity;
uniform float current : hint_range(0., 2.);
uniform float progress : hint_range(0., 1.);
varying float along;
varying vec3 radial;
varying float intensity;

void vertex() {
	// Expand each edge into a capsule with a circular join. The projected
	// width stays legible even when the leader is high above the railhead.
	vec4 p = MODELVIEW_MATRIX * vec4(VERTEX,1.);
	vec3 edge = (mat3(MODELVIEW_MATRIX) * NORMAL)*UV2.x;
	vec3 a = p.xyz - UV2.y*edge;
	vec3 b = a + edge;
	float focal = .5*abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y;
	vec2 s = (b.xy/max(.08,-b.z)-a.xy/max(.08,-a.z))*focal;
	vec2 dir = normalize(s+.000001);
	vec2 side = vec2(dir.y,-dir.x);
	float mpp = max(.0001,-p.z/focal);
	float radius = max(.31*COLOR.g/mpp,2.8+6.41*COLOR.g);
	float end = UV2.y*2.-1.;
	p.xy += (side*UV.x+end*dir)*radius*mpp;
	POSITION = PROJECTION_MATRIX * p;
	along = UV.y;
	float half_length = .5*length(s)/radius;
	radial = vec3(UV.x,end*(half_length+1.),half_length);
	float veil = exp(-opacity*.0046*max(.0,length(p.xyz)-12.));
	// Sub-pixel segments share the energy of the stream passing through them.
	intensity = COLOR.r * veil * mix(.21,1.,smoothstep(.0,.32,half_length));
}

void fragment() {
	vec2 d = vec2(radial.x,max(.0,abs(radial.y)-radial.z));
	float x = dot(d,d);
	float stroke = exp(-x*138.)*8.18+exp(-x*18.)*.95+exp(-x*4.)*.159;
	float leader = 1.-smoothstep(progress,progress+.043,along);
	vec3 tone = mix(vec3(.37,.55,1.),vec3(.96,.92,1.),exp(-x*32.));
	ALBEDO = tone * intensity * current * stroke;
	ALPHA = leader;
}
