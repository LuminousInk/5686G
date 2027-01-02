shader_type spatial;
render_mode cull_disabled;
uniform sampler2D foliage : filter_linear_mipmap, repeat_disable;
uniform float blade_reach = 0.0;
// Where world/look/country_look.gd draws real crowns, these cards begin this many metres off.
uniform float crowns_from = 0.0;
varying vec3 pos;
varying flat float tuft_seed;
void vertex(){
	tuft_seed=fract(dot(MODEL_MATRIX[3].xz,vec2(.711,.483)));
	float tip=clamp(UV.y-step(1.5,UV.y)*2.,0.,1.);
	// Short tufts settle first. Both ends stay buried while the tip and
	// its wind displacement shrink to zero, without an alpha pass.
	if(blade_reach>0.0 && tip>0.0){
		float reach=blade_reach*mix(.55,1.,smoothstep(.25,.84,MODEL_MATRIX[1].y));
		float growth=1.-smoothstep(.64*reach,reach,distance(CAMERA_POSITION_WORLD,MODEL_MATRIX[3].xyz));
		VERTEX.y*=growth;
		tip*=growth;
	}
	pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float gust=sin(dot(pos.xz,vec2(.29,.17))-TIME*1.51);
	float flutter=sin(dot(pos.xz,vec2(.93,.46))-TIME*3.8);
	float bend=tip*tip*(.048+.044*gust+.017*flutter);
	vec3 shift=vec3(bend,0.,bend*.38);
	if(blade_reach>0.0){
		// A leaning blade has a sheared basis. Keep gusts in world metres.
		if(tip>0.) VERTEX+=inverse(mat3(MODEL_MATRIX))*shift;
	}else{
		vec3 axis=vec3(dot(MODEL_MATRIX[0].xyz,MODEL_MATRIX[0].xyz),
			dot(MODEL_MATRIX[1].xyz,MODEL_MATRIX[1].xyz),dot(MODEL_MATRIX[2].xyz,MODEL_MATRIX[2].xyz));
		VERTEX+=(transpose(mat3(MODEL_MATRIX))*shift)/max(axis,vec3(.01));
	}
}
float hash(float n){return fract(sin(n)*43758.5453);}
void fragment(){
	vec3 pigment=pow(COLOR.rgb,vec3(2.2));
	if(UV.y>1.5){
		vec2 local=UV-vec2(0.,2.);
		vec4 leaf=texture(foliage,local);
		if(leaf.a<.32)discard;
		if(crowns_from>0. && smoothstep(crowns_from-16.,crowns_from,length(VERTEX))<=fract(52.9829*fract(dot(floor(FRAGCOORD.xy),vec2(.06711,.00584)))))discard;
		pigment*=mix(.65,2.4,leaf.r)*mix(.48,1.3,local.y);
		// Beside leaves of their own colour, far crowns are dusty green too.
		if(crowns_from>0.){
			pigment=vec3(dot(pigment,vec3(.33)))*vec3(1.55,1.62,.92)+vec3(.012,.014,.006);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
			pigment*=.46;
#endif
		}
		NORMAL=normalize(mat3(VIEW_MATRIX)*vec3(local.x-.5,1.,.23));
	}else if(blade_reach>0.){
		// Fan the stalks from a narrow base. Limit each stalk's height
		// where the fan meets the triangle so no straight edge cuts it off.
		float x=(UV.x-.5)*14./(.53+.4*UV.y)+.5;
		float blade=floor(x);
		float spread=abs(blade)/14.;
		float limit=(1.-1.06*spread)/(1.+.8*spread);
		float seed=blade+tuft_seed*29.;
		float height=limit*mix(.55,.98,hash(seed));
		if(abs(blade)>6. || UV.y>=height)discard;
		float rise=UV.y/height;
		float tone=hash(seed+4.7);
		float bend=(tone-.5)*(.12+.48*rise*rise);
		if(abs(fract(x)-.5+bend)>.43-.36*rise)discard;
		pigment*=mix(.36,1.28,rise)*mix(.72,1.17,tone);
		NORMAL=normalize(mat3(VIEW_MATRIX)*vec3(.1,1.,.12));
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
