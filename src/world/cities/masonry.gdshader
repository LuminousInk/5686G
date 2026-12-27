shader_type spatial;
uniform sampler2D concrete : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bricks : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_n : hint_normal, repeat_enable, filter_linear_mipmap;
varying vec3 pos;
varying vec3 local;
varying vec3 normal;
varying flat float seed;

float hash21(vec2 p) {
	vec3 v = fract(p.xyx*vec3(.103,.110,.123));
	v += dot(v,v.zxy+31.4);
	return fract((v.x+v.z)*v.y);
}
void vertex() {
	vec3 shape = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	// Keep coursing aligned to each rotated facade and to its roofline.
	local = (VERTEX-vec3(0.,.5,0.))*shape;
	pos = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	normal = NORMAL;
	seed = hash21(floor(MODEL_MATRIX[3].xz));
}
void fragment() {
	vec2 wall = vec2(abs(normal.x)>.5 ? local.z : local.x, local.y);
	vec2 uv = abs(normal.y)>.5 ? pos.xz : wall;
	vec3 grain = texture(concrete,uv*.21).rgb;
	float soot = texture(concrete,uv*.042+seed).g;
	vec3 tint = COLOR.rgb*(.46+grain*1.4+soot);
	float hot = float(abs(COLOR.a-.83)<.05 || COLOR.a<.45);
	float glass = 0.;
	float lit = 0.;
	if (abs(normal.y)<.3 && COLOR.a>.74) {
		// Vary the bay width, sill and framing by building rather than
		// repeating the same square opening at every address.
		bool curtain = seed>.78;
		bool mill = seed<.18;
		bool tenement = seed>.42 && seed<.57;
		float bay = curtain ? 1.64 : (mill ? 4.25 : (tenement ? 2.11 : 3.4));
		vec2 layout = wall/vec2(bay,3.5)+vec2(.5,0.);
		vec2 pane = fract(layout);
		vec2 edge = abs(pane-.5);
		float state = hash21(floor(layout)+seed);
		float shell = smoothstep(.18,.31,soot+.08*grain.r);
		if(seed<.38){
			tint *= .42+2.6*texture(bricks,wall*vec2(.28,.34)).rgb;
		}
		// Soot accumulates under sills. Some floors have lost every other pane.
		vec2 frame = vec2(.339,.31);
		if (mill) {
			frame = vec2(.437,.203);
			tint *= vec3(.73,.61,.57);
		} else if (curtain) {
			frame = vec2(.481,.426);
			tint = mix(tint,vec3(.053,.081,.073),.76);
		} else if (tenement) {
			frame = vec2(.273,.354);
			tint *= vec3(.84,.71,.61);
		}
		float opening = max(edge.x-frame.x,edge.y-frame.y);
		float recess = 1.-smoothstep(.01,.045,opening);
		float muntin = min(edge.x,abs(pane.y-.63));
		if (mill) muntin = min(abs(fract(layout.x*4.)-.5)*.25,abs(pane.y-.46));
		if (curtain) muntin = abs(pane.y-.24);
		glass = (1.-smoothstep(-.035,-.017,opening))*smoothstep(.007,.023,muntin);
		glass *= step(.11,state);
		vec3 pane_tint = mix(vec3(.007,.009,.009),vec3(.046,.076,.084),step(.42,state));
		float drip = texture(concrete,wall*vec2(.7,.05)).g;
		tint *= (.52+.44*shell+.25*drip)*(.72+.28*smoothstep(.0,.08,pane.y));
		tint *= 1.-.62*recess;
		tint += vec3(.07,.05,.04)*step(.935,pane.y);
		if (curtain) {
			float reflection = smoothstep(.21,.89,hash21(floor(layout*vec2(.33,.2))+seed));
			pane_tint += vec3(.035,.061,.074)*reflection;
		}
		tint = mix(tint,pane_tint+grain*.039,glass);
		float scorch = smoothstep(.17,.34,soot+.13*drip);
		tint *= mix(.51,1.08,scorch);
		lit = glass*step(.966,state)*(.6+drip);
	}
	ALBEDO = tint*mix(vec3(.69),vec3(.34,.48,.27),hot);
	EMISSION = hot*vec3(.006,.022,.002)*(.4+grain.g+soot);
	EMISSION += mix(vec3(.85,.33,.076),vec3(.19,.93,.063),hot)*lit;
	if(COLOR.a<.2) EMISSION = COLOR.rgb*2.8;
	NORMAL_MAP = texture(stone_n,uv*.22).rgb;
	NORMAL_MAP_DEPTH = .7*(1.-glass);
	ROUGHNESS = mix(.73+grain.b*.23,.25,glass);
}
