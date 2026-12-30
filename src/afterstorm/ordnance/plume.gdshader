shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(1.,.34,.15);
uniform vec3 axis = vec3(0.,0.,-1.);
uniform float phase : hint_range(0.,1.) = 0.;
uniform float spin = 0.;
uniform float charge = 0.;
varying vec2 jet;
varying vec2 across;
varying float skew;

float hash(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * vec3(.1031,.103,.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float eddy(vec2 p) {
	vec2 i = floor(p);
	vec2 q = fract(p);
	q = q*q*(3.-2.*q);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),q.x),
			mix(hash(i+vec2(0.,1.)),hash(i+1.),q.x),q.y);
}

void vertex() {
	vec3 p=MODELVIEW_MATRIX[3].xyz;
	vec3 v=mat3(VIEW_MATRIX)*axis;
	vec2 drift=v.xy+p.xy/max(.015,-p.z)*v.z;
	skew=smoothstep(.004,.43,length(drift));
	jet=normalize(drift+vec2(.00001,.00002));
	across=vec2(-jet.y,jet.x);
	p.xy += VERTEX.xy * vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
	POSITION=PROJECTION_MATRIX*vec4(p,1.);
}

void fragment() {
	// Sight down the plume. The projection of the actual shot supplies
	// longitudinal parallax. A head-on view has no privileged screen axis.
	vec2 p=(UV*2.-1.)*vec2(1.,-1.);
	vec2 q=vec2(dot(p,jet),dot(p,across));
	float fade=1.-smoothstep(.08,1.,phase);
	q.x-=skew*mix(.19,.33,phase);
	q.x/=1.+skew*.68;
	float turn=spin+phase*.7;
	vec2 axis2=vec2(cos(turn),sin(turn));
	q=vec2(dot(q,axis2),dot(q,vec2(-axis2.y,axis2.x)));
	vec2 flow=q*8.4+vec2(spin*7.5,phase*3.2);
	float n=eddy(flow);
	float m=eddy(flow*2.07+1.94);
	float curl=.55*n+.31*m+.14*eddy(flow*4.83);
	q+=vec2(n-.5,m-.5)*(.057+.19*phase);
	float a=atan(q.y+.0001,q.x);
	float r=length(q);
	float fringe=pow(.5+.5*sin(a*5.+2.3*n+spin),8.)*.23;
	fringe+=pow(.5+.5*sin(a*3.-2.*m+2.),4.)*.21;
	float extent=mix(.28,.18,charge)+fringe+curl*.24;
	extent*=1.-.3*phase;
	float width=extent*mix(.44,1.26,smoothstep(.18,.85,curl));
	float flame=(1.-smoothstep(.31,1.,r/max(.01,width)))*fade;
	float filament=pow(max(.0,1.-abs(q.x)*7.),5.)*smoothstep(-.4,.04,q.y)*(1.-smoothstep(.12,.77,q.y));
	float inner=exp(-r*r*42.)*fade;
	vec3 hot=mix(vec3(2.7,.64,.041),vec3(2.8,.17,.015),charge);
	vec3 skin=mix(tint*2.,hot,.43+curl*.53);
	vec3 flame_rgb=mix(skin,vec3(6.,4.7,3.4),min(1.,inner*.96+.23*flame*flame));
	float brightness=inner+flame*(.75+.54*m)+.52*filament*fade;
	float fringe_light=.21*exp(-4.8*r)*fade*(1.-smoothstep(.56,.93,r));
	ALBEDO=flame_rgb;
	ALPHA=clamp(brightness+fringe_light,0.,1.)*(1.-smoothstep(.86,.99,length(p)));
}
