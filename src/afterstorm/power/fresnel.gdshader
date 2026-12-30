shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float power;
varying vec3 point;
varying mat3 forward;

void vertex() {
	point = VERTEX;
	forward = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	// Molded, concentric ridges in front of an old warm carbon filament.
	vec2 u = point.xy / .127;
	float radius = length(u);
	vec2 radial = u / max(.001,radius);
	float step_length = max(.001,fwidth(radius)*11.);
	float crisp = 1.-smoothstep(.18,.71,step_length);
	float ring = radius*11.;
	float tilt = crisp*(fract(ring)-.5);
	float rib = crisp*cos(ring*6.283);
	NORMAL = normalize(NORMAL+(forward*vec3(radial,.0))*.55*tilt);
	float dot_eye = max(.0,dot(normalize(forward[2]),VIEW));
	float cast = mix(.31,1.,pow(dot_eye,19.));
	float grit = sin(190.*u.x+1.8*sin(37.*u.y))*.035*crisp;
	float clear = 1.-smoothstep(.89,1.02,radius);
	float core = exp(-10.*radius*radius);
	float glow = core*3.+(.83+.23*rib-grit)*clear;
	ALBEDO = vec3(.171,.146,.097)*(.54+.46*glow);
	METALLIC = .36;
	ROUGHNESS = .21+grit+.07*abs(tilt);
	EMISSION = mix(vec3(1.,.255,.057),vec3(1.,.642,.271),power) * glow * power * cast * 7.2;
}
