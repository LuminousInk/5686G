// The control map covers 120 m. Each nonzero cell points to an independently
// updated 1.5 m square, containing strength and the time it was pressed.
// Filtering premultiplied time keeps the edge of a sole continuous.
uniform sampler2D print_map : filter_nearest, repeat_disable;
uniform sampler2DArray prints : filter_linear, repeat_disable;
uniform vec2 tread_time = vec2(-1.,0.);
uniform vec4 disturbances[6];

float tread(vec2 p) {
	vec2 cell=p/1.5+40.;
	if (max(abs(p.x),abs(p.y))>59.8) { return 0.; }
	float layer=round(textureLod(print_map,cell/80.,0.).r*255.)-1.;
	if (layer<0.) { return 0.; }
	vec2 placed=textureLod(prints,vec3(fract(cell),layer),0.).rg;
	float age=max(0.,tread_time.x-placed.y/max(.0001,placed.x));
	return placed.r*(1.-smoothstep(12.,92.,age));
}

// A fast wave front with two slower ripples behind it. Larger impulses spread
// farther through the same shallow water. Time is the physics clock.
vec2 interference(vec2 p) {
	vec2 gradient=vec2(0.);
	for (int i=0;i<6;i++) {
		vec4 d=disturbances[i];
		vec2 gap=p-d.xy;
		if (d.z>1.39 || d.w<.02 || dot(gap,gap)>2.6) { continue; }
		float r=length(gap);
		float front=r-(.045+d.z*(.78+.125*d.w));
		float amp=exp(-abs(front)*mix(15.,39.,step(.0,front)))*(1.-smoothstep(.1,1.39,d.z));
		gradient+=gap/max(.032,r)*sin(front*68.)*amp*min(1.65,d.w);
	}
	return gradient;
}
