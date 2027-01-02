shader_type spatial;
render_mode cull_disabled;
global uniform float look_dark;	// the story's night: see looks.gd
// The highway's own ribbon, in the same old asphalt as the ground maps. UV.x is metres from the middle of the road, UV.y metres along it.
// COLOR is the tint the ribbon was laid with: line paint is the only thing on it brighter than tar.
uniform sampler2D road : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D road_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grime : repeat_enable, filter_linear_mipmap;
uniform float road_radius = 8.;
uniform vec3 burn = vec3(1.);
uniform vec3 straw = vec3(0.);	// dry grass over the verge, out on the open road
varying vec2 at;

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
vec3 real(vec3 c) { return pow(max(c,0.),vec3(2.2)); }
vec3 shown(vec3 c) { return pow(max(c,0.),vec3(1./2.2)); }
#else
vec3 real(vec3 c) { return c; }
vec3 shown(vec3 c) { return c; }
#endif

void vertex() {
	at = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}

void fragment() {
	vec3 wide = texture(grime,at*.011).rgb;
	vec3 mid = texture(grime,at*.057+.3).rgb;
	vec3 fine = texture(grime,at*.37).rgb;
	vec2 p1 = at/4.;
	vec4 r = texture(road,p1);
	vec4 rn = texture(road_n,p1);
	vec4 e = texture(soil,p1*1.07);
	vec4 en = texture(soil_n,p1*1.07);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	vec2 p2 = vec2(.8*p1.x-.6*p1.y,.6*p1.x+.8*p1.y)*.83+.37;
	float swap = smoothstep(.42,.58,mid.b);
	r = mix(r,texture(road,p2),swap);
	rn = mix(rn,texture(road_n,p2),swap);
	e = mix(e,texture(soil,p2*1.03),swap);
	en = mix(en,texture(soil_n,p2*1.03),swap);
#endif
	r.rgb = real(r.rgb);
	e.rgb = real(e.rgb);
	float across = abs(UV.x);
	// Two wheel lines in each lane, rubbed dark and smooth; oil between them.
	float lane = across-(road_radius>6. ? 1.98+3.46*step(3.7,across) : 2.23);
	float wheel = smoothstep(.55,.15,abs(abs(lane+(mid.g-.5)*.3)-.82));
	float oil = smoothstep(.8,.1,abs(lane))*smoothstep(.35,.75,mid.b);
	vec3 c = mix(r.rgb*1.55,vec3(dot(r.rgb,vec3(.33)))*vec3(1.62,1.60,1.55),.45);
	c *= 1.-.16*wheel-.26*oil;
	// Lengths that were dug up and laid again, newer and darker, each sealed round its edge.
	float piece = UV.y+sign(UV.x)*5.7;
	vec2 id = vec2(floor(piece/23.),sign(UV.x));
	float luck = fract(sin(dot(id,vec2(12.99,78.23)))*437.58);
	vec2 edge = abs(vec2(lane-.2,mod(piece,23.)-9.-6.*luck))-vec2(1.1,1.4+4.*luck);
	float seam = max(edge.x,edge.y)+(fine.r-.5)*.10;
	float patch_ = step(.52,luck)*smoothstep(.03,-.03,seam);
	c *= 1.-.34*patch_;
	c *= 1.-.55*step(.52,luck)*smoothstep(.07,.02,abs(seam));
	// Tar poured along the old cracks.
	float crack = smoothstep(.022,.006,abs(texture(grime,at*.043+.6).r-.5))*smoothstep(.40,.62,wide.g);
	c *= 1.-.5*crack;
	// Lines wear first under the wheels, and where the aggregate stands up through them.
	float line = step(.6,COLOR.r);
	float left = line*smoothstep(.30,.52,fine.b*.42+mid.r*.36+r.a*.34)*(1.-.97*patch_);
	vec3 paint = pow(COLOR.rgb,vec3(2.2));
	paint = mix(paint,vec3(dot(paint,vec3(.33))),.30)*(.42+.30*fine.g);
	c = mix(c,paint,left*.86);
	// Silt drifts in from both edges and off the verge.
	float margin = road_radius-across;
	float blown = smoothstep(.50,1.05,mid.r*.36+wide.b*.34+(.5-r.a)*.7+smoothstep(3.2,0.,margin)*.46-wheel*.22);
	float off = smoothstep(.15,-.45,margin+(fine.g-.5)*.9+(r.a-.5)*.7);
	vec3 dust = vec3(.262,.204,.143)*burn*(.80+.4*e.a);
	c = mix(c,dust,blown*.55);
	vec3 dirt = e.rgb*vec3(.92,.90,.88)*burn;
	dirt = mix(dirt,straw*(.62+.5*mid.g+.25*fine.r),step(.001,straw.r)*(.35+.40*smoothstep(.35,.65,mid.b)));
	// The poured side of the deck shows where the verge drops away.
	float steep = smoothstep(.75,.35,abs((INV_VIEW_MATRIX*vec4(NORMAL,0.)).y));
	dirt = mix(dirt,vec3(.17,.16,.145)*(.6+.7*mid.r),steep);
	c = mix(c,dirt,off)*(.88+.24*wide.b);
	ALBEDO = shown(c);
	ALBEDO *= look_dark;
	vec2 n = mix((rn.rg-.5)*(1.-.7*blown),(en.rg-.5)*1.1,off)*2.;
	n *= 1.-.6*patch_;
	ROUGHNESS = mix(mix(rn.b-.10*wheel-.12*oil,.95,blown),en.b,off);
	SPECULAR = .35;
	NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(n.x,0.,-n.y)*.9*(1.-steep));
}
