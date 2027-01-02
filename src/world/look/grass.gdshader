shader_type spatial;
render_mode cull_disabled, diffuse_burley;
global uniform float look_dark;	// the story's night: see looks.gd
// Dry grass and weeds on crossed cards. Two plants share the map; each card picks one.
uniform sampler2D plants : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform float cut : hint_range(0.,1.) = .38;
uniform float weeds : hint_range(0.,1.) = .35;
global uniform vec4 storm;
varying flat float which;
varying flat float tone;
varying vec3 upward;
varying float rise;

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
// The phone renderer lights in display space: read maps to real light, work there, hand back display values.
vec3 real(vec3 c) { return pow(max(c,0.),vec3(2.2)); }
vec3 shown(vec3 c) { return pow(max(c,0.),vec3(1./2.2)); }
#else
vec3 real(vec3 c) { return c; }
vec3 shown(vec3 c) { return c; }
#endif

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec2 spot = floor(at.xz*.9);
	which = step(fract(sin(dot(spot,vec2(12.9898,78.233)))*43758.5453),weeds);
	tone = .78+.44*fract(sin(dot(at.xz,vec2(39.346,11.135)))*24634.6345);
	rise = UV.y<.5 ? 1. : 0.;
	float gust = .5+storm.y*3.;
	float sway = sin(TIME*1.7+at.x*.7+at.z*.5)+.5*sin(TIME*3.9+at.x*1.9);
	// Cards this tall are a tree's crown, and leaves.gdshader draws that.
	VERTEX *= step(length(MODEL_MATRIX[1].xyz),1.5);
	VERTEX.x += rise*sway*.018*gust;
	// Lit like the soft mound it stands for, not like a sheet of paper.
	upward = normalize(vec3(VERTEX.x*.9,1.1,.25));
}

void fragment() {
	vec2 at = vec2((clamp(UV.x,.004,.996)+which)*.5,clamp(UV.y,.004,.996));
	vec4 c = texture(plants,at);
	c.rgb = real(c.rgb);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	float lod = log2(max(length(dFdx(at)),length(dFdy(at)))*float(textureSize(plants,0).x));
#else
	float lod = textureQueryLod(plants,at).x;
#endif
	// Keep the clump as full in the distance as it is close up.
	float a = c.a*(1.+max(0.,lod)*.28);
	ALBEDO = shown(c.rgb*tone*(.42+.58*smoothstep(1.,.35,UV.y)));
	ALBEDO *= look_dark;
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = cut;
	NORMAL = normalize((VIEW_MATRIX*MODEL_MATRIX*vec4(upward,0.)).xyz);
	BACKLIGHT = shown(c.rgb*.55);
	ROUGHNESS = .92;
	SPECULAR = .18;
}
