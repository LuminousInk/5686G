shader_type spatial;
// Full daylight (world/look): lit windows and the green glow fade, walls darken a little.
uniform float daylight : hint_range(0.,1.) = 0.;
// Under a moon (world/look) the eye loses colour, brick red first.
uniform float moonlight : hint_range(0.,1.) = 0.;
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
		vec2 layout = wall / vec2(seed>.66 ? 2.35 : 3.4,3.5) + vec2(.5,0.);
		vec2 pane = fract(layout);
		vec2 edge = abs(pane-.5);
		float state = hash21(floor(layout)+seed);
		float shell = smoothstep(.18,.31,soot+.08*grain.r);
		if(seed<.38){
			tint *= .42+2.6*texture(bricks,wall*vec2(.28,.34)).rgb;
		}
		// Soot accumulates under sills. Some floors have lost every other pane.
		vec2 frame = vec2(seed>.66 ? .432:.34,.31);
		float opening = max(edge.x-frame.x,edge.y-frame.y);
		float recess = 1.-smoothstep(.01,.045,opening);
		float muntin = min(edge.x,abs(pane.y-.63));
		glass = (1.-smoothstep(-.035,-.017,opening))*smoothstep(.007,.023,muntin);
		glass *= step(.11,state);
		vec3 pane_tint = mix(vec3(.007,.009,.009),vec3(.046,.076,.084),step(.42,state));
		float drip = texture(concrete,wall*vec2(.7,.05)).g;
		tint *= (.52+.44*shell+.25*drip)*(.72+.28*smoothstep(.0,.08,pane.y));
		tint *= 1.-.62*recess;
		tint += vec3(.07,.05,.04)*step(.935,pane.y);
		tint = mix(tint,pane_tint+grain*.039,glass);
		lit = glass*step(.966,state)*(.6+drip);
	}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// The phone renderer lights in display space, which drives warm walls to orange in full sun.
	tint = mix(tint,vec3(dot(tint,vec3(.33)))*vec3(1.12,1.,.88),.80*daylight)*(1.-.16*daylight);
	tint = mix(tint,vec3(dot(tint,vec3(.30,.50,.20)))*vec3(1.05,1.,1.02),.72*moonlight);
#endif
	ALBEDO = tint*mix(mix(vec3(.69),vec3(.34,.48,.27),hot),mix(vec3(.52),vec3(.40,.44,.34),hot),daylight);
	EMISSION = hot*vec3(.006,.022,.002)*(.4+grain.g+soot);
	EMISSION += mix(vec3(.85,.33,.076),vec3(.19,.93,.063),hot)*lit;
	if(COLOR.a<.2) EMISSION = COLOR.rgb*2.8;
	EMISSION *= 1.-.93*daylight;
	NORMAL_MAP = texture(stone_n,uv*.22).rgb;
	NORMAL_MAP_DEPTH = .7*(1.-glass);
	ROUGHNESS = mix(.73+grain.b*.23,.25,glass);
}
