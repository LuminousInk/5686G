shader_type spatial;
global uniform float look_dark;	// the story's night: see looks.gd
// Live oak bark: short dark furrows along the limb, grey plates between them, lichen on the upper side.
uniform sampler2D grime : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world;
varying vec2 uv;
varying vec3 facing;

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
vec3 shown(vec3 c) { return pow(max(c,0.),vec3(1./2.2)); }
#else
vec3 shown(vec3 c) { return c; }
#endif

void vertex() {
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	uv = vec2(UV.x*max(1.,floor(size.x*2.6+.5)),VERTEX.y*size.y*.45+MODEL_MATRIX[3].x*.37);
	facing = normalize((MODEL_MATRIX*vec4(NORMAL,0.)).xyz);
}

float plates(vec2 p) {
	float wander = texture(grime,p*vec2(.5,.6)+.3).g-.5;
	float a = texture(grime,vec2(p.x+wander*.16,p.y*.30)).r;
	float b = texture(grime,vec2(p.x*2.+wander*.2,p.y*.62)+.41).b;
	return smoothstep(.28,.66,a*.6+b*.4);
}

void fragment() {
	float h = plates(uv);
	vec2 e = vec2(.012,.02);
	vec2 slope = vec2(plates(uv+vec2(e.x,0.))-h,plates(uv+vec2(0.,e.y))-h);
	float near = 1.-smoothstep(12.,45.,length(VERTEX));
	float lichen = smoothstep(.50,.68,texture(grime,world.xz*.31+world.y*.23).g)*smoothstep(-.3,.6,facing.y)*.6;
	vec3 colour = mix(vec3(.030,.024,.019),vec3(.165,.138,.112),h)*(.75+.5*texture(grime,world.xy*.4+world.z*.17).r);
	colour = mix(colour,vec3(.20,.205,.155),lichen*h);
	// Ground soot and mud on the foot of the trunk is the soil's own shade.
	ALBEDO = shown(colour);
	ALBEDO *= look_dark;
	vec3 along = normalize(cross(vec3(0.,1.,.001),facing));
	vec3 n = normalize(facing-(along*slope.x*1.6+vec3(0.,1.,0.)*slope.y*.7)*near);
	NORMAL = normalize((VIEW_MATRIX*vec4(n,0.)).xyz);
	ROUGHNESS = .94;
	SPECULAR = .2;
}
