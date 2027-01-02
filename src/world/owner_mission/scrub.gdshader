shader_type spatial;
render_mode cull_disabled;
uniform sampler2D foliage : filter_linear_mipmap, repeat_disable;
varying vec3 pos;
void vertex(){
	pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float tip=UV.y>1.5 ? UV.y-2. : max(UV.y,0.);
	VERTEX.x+=tip*tip*.095*sin(TIME*2.3+dot(pos.xz,vec2(.32,.19)));
}
float hash(float n){return fract(sin(n)*43758.5453);}
void fragment(){
	vec3 pigment=pow(COLOR.rgb,vec3(2.2));
	if(UV.y>1.5){
		vec2 local=UV-vec2(0.,2.);
		vec4 leaf=texture(foliage,local);
		// Forked, dusty foliage. Break up the opaque centre of crossed
		// cards and retain the darker sheltered face of each branch.
		float canopy = smoothstep(.14,.87,local.y);
		float glint = hash(dot(floor(pos*13.1),vec3(11.3,7.1,1.8)));
		float rim = smoothstep(.21,.49,abs(local.x-.5));
		float bare = smoothstep(.4,.83,local.y+rim*.23);
		if(leaf.a<.39+.18*glint+.11*rim || glint<.105+.09*canopy+.11*rim+.18*bare)discard;
		float lobe = .5+.5*sin(dot(pos,vec3(7.16,.79,4.5))+.37*leaf.r);
		vec3 sage = mix(vec3(.56,.52,.404),vec3(.60,.692,.59),lobe);
		vec3 straw = mix(vec3(.125,.071,.026),vec3(.21,.165,.084),lobe);
		pigment = mix(pigment*sage,straw,.43)*mix(.69,1.46,leaf.r)*mix(.43,1.09,local.y);
		pigment *= .62+.55*glint;
		// Dry, thin leaves transmit some skylight even on a backlit branch.
		EMISSION = vec3(.0048,.0036,.0023)+pigment*(.053+.064*canopy);
		AO = .63+.34*canopy;
		NORMAL=normalize(mat3(VIEW_MATRIX)*vec3(1.7*local.x-.85,.52+canopy*.46,.18+.5*lobe));
	}else if(UV.y>=0.){
		// Fan individual blades apart, leaving a dark, dense basal rosette.
		float x=(UV.x-.5)*12./max(.04,1.-UV.y*.69);
		float blade=floor(x);
		float height=.38+.62*hash(blade+3.1);
		if(UV.y>height || abs(fract(x)-.5)>.55-.36*UV.y)discard;
		pigment*=mix(.29,1.34,UV.y)*(.69+.55*hash(blade+2.7));
		NORMAL=normalize(mat3(VIEW_MATRIX)*vec3(.1,1.,.12));
	}else{
		float fleck=hash(dot(floor(pos*7.),vec3(3.7,6.1,1.81)));
		pigment*=.7+.5*fleck;
	}
	ALBEDO=pigment;
	ROUGHNESS=.96;
}
