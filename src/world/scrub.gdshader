shader_type spatial;
render_mode cull_disabled;
uniform sampler2D foliage : filter_linear_mipmap, repeat_disable;
uniform float blade_reach = 0.0;
// Sun through a leaf from behind. Tips and sparse clumps are thin, bark never is.
uniform float leaf_light : hint_range(0.0, 1.0) = 1.0;
varying vec3 pos;
varying flat float tuft_seed;
varying vec3 through;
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
	float thin=0.;
	if(UV.y>1.5){
		vec2 local=UV-vec2(0.,2.);
		vec4 leaf=texture(foliage,local);
		if(leaf.a<.32)discard;
		pigment*=mix(.65,2.4,leaf.r)*mix(.48,1.3,local.y);
		// The mask fades where a clump runs out, which is where it is thinnest.
		thin=mix(.50,.16,smoothstep(.32,.95,leaf.a))*mix(.55,1.,local.y);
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
		thin=.12+.40*rise*rise;
		NORMAL=normalize(mat3(VIEW_MATRIX)*vec3(.1,1.,.12));
	}else if(UV.y>=0.){
		// Fan individual blades apart, leaving a dark, dense basal rosette.
		float x=(UV.x-.5)*12./max(.04,1.-UV.y*.69);
		float blade=floor(x);
		float height=.38+.62*hash(blade+3.1);
		if(UV.y>height || abs(fract(x)-.5)>.55-.36*UV.y)discard;
		pigment*=mix(.29,1.34,UV.y)*(.69+.55*hash(blade+2.7));
		thin=.10+.38*UV.y*UV.y;
		NORMAL=normalize(mat3(VIEW_MATRIX)*vec3(.1,1.,.12));
	}else{
		float fleck=hash(dot(floor(pos*7.),vec3(3.7,6.1,1.81)));
		pigment*=.7+.5*fleck;
	}
	ALBEDO=pigment;
	ROUGHNESS=.96;
	// What comes through is yellower than what bounces off.
	through=vec3(1.30,1.14,.46)*thin*leaf_light;
}

// The engine's own matt shading, written out because light() replaces it, plus what
// shines through: a little from any side, far more when the sun stands behind the
// leaf and the eye looks towards it.
void light(){
	vec3 halfway=normalize(VIEW+LIGHT);
	float nl=clamp(dot(NORMAL,LIGHT),0.,1.);
	float nv=max(abs(dot(NORMAL,VIEW)),1e-4);
	float nh=clamp(dot(NORMAL,halfway),0.,1.);
	float lh=clamp(dot(LIGHT,halfway),0.,1.);
	vec3 lit=LIGHT_COLOR*ATTENUATION;
	float graze=2.*lh*lh*ROUGHNESS-.5;
	float face=nl/PI*(1.+graze*pow(1.-nv,5.))*(1.+graze*pow(1.-nl,5.));
	float alpha=ROUGHNESS*ROUGHNESS;
	float spread=alpha/(1.-nh*nh+nh*nh*alpha*alpha);
	float mask=.5/mix(2.*nl*nv,nl+nv,alpha);
	float into=clamp(dot(-VIEW,LIGHT),0.,1.);
	into*=into;
	DIFFUSE_LIGHT+=lit*(face+through*(.22*(1.-nl)+3.3*into*into)/PI);
	SPECULAR_LIGHT+=lit*nl*spread*spread/PI*mask*(.04+.96*pow(1.-lh,5.))*SPECULAR_AMOUNT;
}
