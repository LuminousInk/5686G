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
		float canopy = smoothstep(.18,.84,local.y);
		float glint = hash(dot(floor(pos*13.1),vec3(11.3,7.1,1.8)));
		if(leaf.a<.37+.18*glint || glint<.075+.11*canopy)discard;
		float lobe = .5+.5*sin(dot(pos,vec3(7.16,.79,4.5))+.37*leaf.r);
		vec3 sage = mix(vec3(.56,.52,.404),vec3(.60,.692,.59),lobe);
		pigment = mix(pigment,pigment*sage,.82)*mix(.41,1.59,leaf.r)*mix(.36,1.14,local.y);
		pigment *= .62+.55*glint;
		AO = .38+.57*canopy;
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
