shader_type spatial;
render_mode cull_disabled;
global uniform float look_dark;	// the story's night: see looks.gd
// Standing water with something alive in its light: clear blue-green over the light below, scum where the wind leaves it.
uniform sampler2D grime : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 deep = vec3(.004,.075,.070);
uniform vec3 lit = vec3(.05,.62,.52);
uniform float glow = 1.;
uniform vec2 half_size = vec2(47.5,20.);
varying vec3 world;
varying vec2 flat_at;

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
vec3 shown(vec3 c) { return pow(max(c,0.),vec3(1./2.2)); }
#else
vec3 shown(vec3 c) { return c; }
#endif

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	flat_at = VERTEX.xz;
}

void fragment() {
	float t = TIME*.012;
	vec2 a = texture(grime,world.xz*.090+vec2(t,t*.6)).rg;
	vec2 b = texture(grime,world.xz*.27-vec2(t*1.4,t)).rg;
	float slow = texture(grime,world.xz*.013+vec2(t*.1,0.)).b;
	float edge = min(half_size.x-abs(flat_at.x),half_size.y-abs(flat_at.y));
	float shore = 1.-smoothstep(0.,4.5,edge+(a.r-.5)*4.);
	float scum = smoothstep(.56,.72,slow*.55+a.r*.35+shore*.34);
	// What glows is under the water: brightest away from the edge, in slow clouds.
	float under = smoothstep(.20,.75,slow*.6+a.g*.4)*(1.-.55*shore);
	vec3 water = mix(deep,lit,under*.35);
	vec3 skin = mix(vec3(.17,.15,.085),vec3(.30,.27,.16),b.g);
	ALBEDO = shown(mix(water,skin,scum));
	ALBEDO *= look_dark;
	ROUGHNESS = mix(.06,.85,scum);
	SPECULAR = .5;
	vec3 wave = normalize(vec3((a.r-.5)*.10+(b.r-.5)*.07,1.,(a.g-.5)*.10+(b.g-.5)*.07));
	NORMAL = normalize((VIEW_MATRIX*vec4(wave,0.)).xyz);
	EMISSION = shown(lit*under*(1.-scum)*.55*glow);
}
