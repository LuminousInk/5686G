shader_type spatial;
render_mode cull_disabled;
global uniform float look_dark;	// the story's night: see looks.gd
// Limestone beside the road. The blocks are cut with few, flat faces: here each face is broken up by beds, cracks and
// chips, so that light falls on it as it does on weathered stone.
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grime : repeat_enable, filter_linear_mipmap;
uniform vec3 soil = vec3(.235,.165,.105);
varying vec3 pos;
varying vec3 facing;

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
vec3 real(vec3 c) { return pow(max(c,0.),vec3(2.2)); }
vec3 shown(vec3 c) { return pow(max(c,0.),vec3(1./2.2)); }
#else
vec3 real(vec3 c) { return c; }
vec3 shown(vec3 c) { return c; }
#endif

void vertex() {
	pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	facing = mat3(MODEL_MATRIX)*NORMAL;
}

// Height of the broken face, for its light: big lumps, then the beds, which weather back in lines.
float lump(vec3 p, vec3 w) {
	float h = texture(grime,p.zy*.13).r*w.x+texture(grime,p.xz*.13).r*w.y+texture(grime,p.xy*.13).r*w.z;
	float bed = p.y*2.1+h*1.3;
	return h*.62+.16*smoothstep(.0,.35,abs(fract(bed)-.5))*(1.-w.y);
}

void fragment() {
	vec3 n = normalize(facing);
	vec3 w = pow(abs(n),vec3(4.));
	w /= w.x+w.y+w.z;
	float away = length(VERTEX);
	float near = 1.-smoothstep(40.,120.,away);
	vec3 a = texture(stone,pos.zy*.34).rgb*w.x+texture(stone,pos.xz*.34).rgb*w.y+texture(stone,pos.xy*.34).rgb*w.z;
	vec2 tx = texture(stone_n,pos.zy*.34).rg-.5;
	vec2 ty = texture(stone_n,pos.xz*.34).rg-.5;
	vec2 tz = texture(stone_n,pos.xy*.34).rg-.5;
	vec3 fine = vec3(0.,tx.y,tx.x)*w.x+vec3(ty.x,0.,ty.y)*w.y+vec3(tz.x,tz.y,0.)*w.z;
	float h = lump(pos,w);
	// The slope of that height, from the screen: no more lookups, and it fades before it can shimmer.
	vec3 px = dFdx(pos);
	vec3 py = dFdy(pos);
	vec3 r1 = cross(py,n);
	vec3 r2 = cross(n,px);
	float det = dot(px,r1);
	vec3 slope = sign(det)*(dFdx(h)*r1+dFdy(h)*r2)/max(abs(det),1e-5);
	slope = clamp(slope,-1.4,1.4);
	vec3 m = normalize(n+fine*1.5*near-slope*.85*near);
	vec3 broad = texture(grime,pos.xz*.031+pos.y*.07).rgb;
	vec3 patchy = texture(grime,pos.xz*.19+pos.y*.23).rgb;
	vec3 c = real(a)*mix(vec3(1.),real(COLOR.rgb)*2.1,.45);
	c *= .62+.75*h;
	// Beds stand out pale, and the gaps between them hold dirt.
	float gap = 1.-smoothstep(.02,.16,abs(fract(pos.y*2.1+1.3*(h-.1)/.62)-.5));
	c *= 1.-.42*gap*(1.-w.y);
	// Black lichen on top and where rain runs, grey-green in the shade, soil thrown up at the foot.
	c = mix(c,vec3(.050,.047,.042),.55*smoothstep(.55,.72,patchy.r*.6+broad.g*.4)*(.35+.65*max(n.y,0.)));
	c = mix(c,vec3(.15,.155,.10),.40*smoothstep(.58,.74,patchy.b)*smoothstep(.2,-.5,n.x));
	c = mix(c,soil*(.7+.6*patchy.g),.55*smoothstep(.45,.95,n.y)*smoothstep(.35,.6,broad.b)+.10);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	c = mix(c,vec3(dot(c,vec3(.33)))*vec3(1.10,1.,.88),.35);
#endif
	ALBEDO = shown(clamp(c,0.,.8));
	ALBEDO *= look_dark;
	ROUGHNESS = .94;
	SPECULAR = .25;
	NORMAL = normalize(mat3(VIEW_MATRIX)*m);
}
