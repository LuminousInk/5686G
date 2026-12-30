shader_type spatial;
render_mode specular_schlick_ggx;

uniform float charge = 0.0;
uniform float phase = 0.0;
varying vec3 point;

void vertex() {
	point = VERTEX;
}

void fragment() {
	float ring = atan(point.z, point.x);
	float h = point.y * 3.;
	float end = smoothstep(.0,.32,1.-abs(h));
	float line = .11*sin(h*16.+phase*2.5)+.17*sin(h*5.-phase*3.2)+.042*cos(h*51.+phase);
	float rim = pow(1.-max(dot(NORMAL,VIEW),0.),2.);
	float strand = abs(sin(2.*ring+line+phase*.15));
	float filament = exp(-strand*10.)*(.84+.16*cos(4.*phase-h*8.));
	float bands = .07*cos(h*91.+phase*2.);
	vec3 gas = mix(vec3(.034,.17,.15),vec3(.06,.97,.73),charge);
	ROUGHNESS = .215;
	METALLIC = .14;
	SPECULAR = .87;
	ALBEDO = vec3(.032,.084,.076);
	EMISSION = gas * end * (.14+.86*charge) * (.68+2.2*filament+rim*1.1+bands);
}
