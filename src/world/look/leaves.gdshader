shader_type spatial;
render_mode cull_disabled, diffuse_burley;
global uniform float look_dark;	// the story's night: see looks.gd
// A live oak's leaves, on cards that stand round in a loose ball. COLOR.r is how deep in the ball a card sits, COLOR.g picks its spray.
uniform sampler2D sprays : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform float cut : hint_range(0.,1.) = .48;
uniform float reach = 0.;	// past this many metres the scrub's own cards take over; 0 is never
global uniform vec4 storm;
varying flat float tone;
varying flat float dry;
varying vec2 at;

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
vec3 real(vec3 c) { return pow(max(c,0.),vec3(2.2)); }
vec3 shown(vec3 c) { return pow(max(c,0.),vec3(1./2.2)); }
#else
vec3 real(vec3 c) { return c; }
vec3 shown(vec3 c) { return c; }
#endif

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float pick = fract(sin(dot(root.xz+root.y,vec2(39.346,11.135)))*24634.6345);
	tone = .80+.40*pick;
	dry = fract(pick*7.31);
	// Most balls are green, one in six has died back to brown.
	float spray = dry>.84 ? 3. : floor(COLOR.g*2.99);
	at = (clamp(UV,.006,.994)+vec2(mod(spray,2.),floor(spray*.5)))*.5;
	float gust = .5+storm.y*3.;
	vec3 here = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float sway = sin(TIME*1.3+here.x*.5+here.z*.4)+.4*sin(TIME*4.1+here.x*2.3+here.y*1.7);
	VERTEX += vec3(.010,.005,.006)*sway*gust;
}

void fragment() {
	vec4 c = texture(sprays,at);
	c.rgb = real(c.rgb);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	float lod = log2(max(length(dFdx(at)),length(dFdy(at)))*float(textureSize(sprays,0).x));
#else
	float lod = textureQueryLod(sprays,at).x;
#endif
	float deep = mix(.16,1.08,COLOR.r);
	// Dust lies on everything here, and greys the green.
	vec3 leaf = mix(c.rgb,vec3(dot(c.rgb,vec3(.33)))*vec3(1.12,1.02,.78),.16+.25*dry)*1.08;
	ALBEDO = shown(leaf*tone*deep);
	ALBEDO *= look_dark;
	ALPHA = c.a*(1.+max(0.,lod)*.10);
	if (reach>0. && smoothstep(reach-16.,reach,length(VERTEX))>fract(52.9829*fract(dot(floor(FRAGCOORD.xy),vec2(.06711,.00584))))) discard;
	ALPHA_SCISSOR_THRESHOLD = cut;
	// Lit like the ball it belongs to.
	NORMAL = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	BACKLIGHT = shown(leaf*vec3(.55,.60,.25)*deep);
	ROUGHNESS = .62;
	SPECULAR = .28;
}
