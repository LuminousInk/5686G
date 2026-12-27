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
		if(leaf.a<.32)discard;
		pigment*=mix(.65,2.4,leaf.r)*mix(.48,1.3,local.y);
		NORMAL=normalize(mat3(VIEW_MATRIX)*vec3(local.x-.5,1.,.23));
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
