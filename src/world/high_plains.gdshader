shader_type sky;

// Two high-altitude layers crossing at different bearings. Use angular
// coordinates so the skyline doesn't swim when the observer moves.
float grain(vec2 p) {
	vec3 v = fract(vec3(p.xyx)*vec3(.1031,.1137,.0973));
	v += dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float value(vec2 p) {
	vec2 q = floor(p);
	vec2 t = fract(p);
	t = t*t*(3.-2.*t);
	return mix(mix(grain(q),grain(q+vec2(1.,0.)),t.x),
		mix(grain(q+vec2(0.,1.)),grain(q+1.),t.x),t.y);
}
float billows(vec2 p) {
	float s = 0.;
	float amp = .52;
	for(int i=0;i<6;i++){
		s += value(p)*amp;
		p = mat2(vec2(1.61,-1.24),vec2(1.24,1.61))*p+17.7;
		amp *= .49;
	}
	return s;
}
void sky(){
	vec3 d = EYEDIR;
	vec3 sun = LIGHT0_DIRECTION;
	float h = max(d.y,0.);
	float alignment = max(dot(d,sun),0.);
	vec3 air = mix(vec3(.53,.48,.41),vec3(.053,.196,.391),smoothstep(.005,.47,pow(h,.64)));
	air = mix(air,vec3(.024,.089,.256),smoothstep(.34,1.,h));
	air += vec3(1.,.73,.47)*(.55*pow(alignment,7.)+.85*pow(alignment,82.));
	if(d.y>.006) {
		vec2 p = d.xz/(h+.105)*1.82 + vec2(27.,49.);
		float wisps = billows(p*vec2(.89,3.7)+9.);
		air += smoothstep(.57,.81,wisps)*smoothstep(.01,.34,h)*.265;
		float mass = billows(p);
		float cover = smoothstep(.518,.675,mass+.052*wisps)*smoothstep(.008,.18,h);
		float light = clamp((mass-billows(p+sun.xz*.123))*4.+.52,0.,1.);
		vec3 cloud = mix(vec3(.366,.403,.473),vec3(1.57,1.41,1.24),light);
		cloud += vec3(1.35,.92,.62)*pow(alignment,4.)*(1.-smoothstep(.52,.69,mass));
		air = mix(air,cloud,cover*.97);
		air += vec3(1.,.78,.53)*(5.*pow(alignment,900.)+30.*smoothstep(.99991,.99998,alignment))*(1.-cover*.96);
	}
	COLOR = mix(vec3(.225,.146,.099),air,smoothstep(-.23,.002,d.y));
}
