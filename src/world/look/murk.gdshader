shader_type spatial;
global uniform float look_dark;	// the story's night: see looks.gd
// What is left in the canal: a hand's depth of brown water, a skin of scum and dust drawn out along it, clear only where something stirs.
uniform sampler2D ripples : repeat_enable, filter_linear_mipmap;
uniform sampler2D grime : repeat_enable, filter_linear_mipmap;
varying vec2 flow;

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
vec3 shown(vec3 c) { return pow(max(c,0.),vec3(1./2.2)); }
#else
vec3 shown(vec3 c) { return c; }
#endif

void vertex() {
	flow = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}

void fragment() {
	vec2 ripple = texture(ripples,flow*vec2(.34,.67)+TIME*vec2(.006,.014)).rg+texture(ripples,flow.yx*.24+TIME*vec2(.007,-.004)).gr-1.;
	float bank = smoothstep(.30,.50,abs(UV.x-.5)+.06*ripple.x);
	vec2 drift = vec2(flow.x*.16,flow.y*.045)+TIME*vec2(0.,.0008);
	vec3 film = texture(grime,drift).rgb;
	float fine = texture(grime,flow*.61+ripple*.02).g;
	float scum = smoothstep(.50,.66,film.r*.72+fine*.28+bank*.16);
	vec3 water = mix(vec3(.030,.034,.020),vec3(.085,.066,.036),bank);
	vec3 skin = mix(vec3(.105,.100,.045),vec3(.165,.135,.085),fine);
	ALBEDO = shown(mix(water,skin,scum*.85));
	ALBEDO *= look_dark;
	NORMAL_MAP = vec3(.5+ripple*.20*(1.-.75*scum),1.);
	ROUGHNESS = mix(.09,.80,scum);
	SPECULAR = .42;
}
