shader_type spatial;
render_mode cull_disabled;

// UV.x is signed distance from the road centre. UV.y is chainage along the
// draped spline, so wheel wear follows bends and never resets at cell seams.
uniform float road_radius = 8.;
uniform sampler2D wear : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D flint : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D earth : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D chippings : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
varying vec2 ground;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.)).xz;
}

float variation(vec2 id) {
	vec3 p = fract(id.xyx * vec3(.1031, .1030, .0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec2 turn = vec2(.8*ground.x-.6*ground.y, .6*ground.x+.8*ground.y);
	vec3 broad = texture(wear,turn*.0041).rgb;
	vec3 silt = texture(wear,ground*.027).rgb;
	vec3 grit = texture(wear,turn*.331).rgb;
	vec2 chip_uv = ground*.182;
	vec3 mineral = texture(flint,chip_uv).rgb;
	float detail = 1.-smoothstep(32.,125.,length(VERTEX));
	float stone = .51+.42*grit.b+.52*mineral.r+.23*broad.r;
	vec3 tar = mix(vec3(.052,.050,.049),vec3(.108,.091,.076),silt.r)*stone;

	// Patches have different widths, lengths and positions in each lane.
	float across = abs(UV.x);
	float lane = road_radius>6. ? step(3.7,across) : 0.;
	float centre = road_radius>6. ? 1.98+3.46*lane : 2.23;
	float x = across-centre;
	float along = UV.y + sign(UV.x)*5.71 + lane*9.43;
	vec2 id = vec2(floor(along/17.),sign(UV.x)*(1.+lane));
	float a = variation(id);
	float b = variation(id+13.);
	float z = mod(along,17.) - (5.+6.*b);
	vec2 edge = abs(vec2(x+(b-.5)*1.34,z))-vec2(.42+.63*b,1.+2.85*a);
	float seam = max(edge.x,edge.y) + (grit.r-.5)*.15 + (grit.b-.5)*.047;
	float feather = clamp(fwidth(seam),.012,.18);
	float show = step(.64,a)*detail;
	float seal = (1.-smoothstep(.025,.043+feather,abs(seam)))*show;
	float repair = (1.-smoothstep(-feather,feather,seam))*show;
	tar *= 1.-repair*(.27+.4*b);

	// Oxidised asphalt, filled cracks and two burnished wheel paths.
	float split = (1.-smoothstep(.08,.58,silt.g))*smoothstep(.24,.59,broad.r);
	float crack = max(split,(1.-smoothstep(.008,.073,mineral.r))*detail);
	float track = abs(abs(x+(silt.b-.5)*.16)-.79);
	float polished = (1.-smoothstep(.068,.38,track))*mix(.38,1.,silt.r);
	tar *= 1.-.24*polished;
	float paint = step(.6,COLOR.r)*smoothstep(.26,.54,.48*grit.b+.42*silt.r+.24*mineral.r);
	paint *= (1.-.98*repair)*(.64+.25*grit.r);
	vec3 surface = mix(tar,pow(COLOR.rgb,vec3(2.2)),paint);
	surface *= (1.-.69*crack)*(1.-.68*seal);

	// Caliche fans cross the white line in places and retreat on worn paths.
	float margin = road_radius-across;
	float spread = (silt.r-.47)*1.9+(grit.b-.52)*.55+(broad.b-.45)*1.47;
	float fan = 1.-smoothstep(-.52,1.13,margin-spread);
	float dune = smoothstep(.65,.9,broad.r*.42+silt.r*.42+grit.r*.23);
	float dust = max(fan,dune*.7)*(1.-.72*polished);
	vec3 shoulder = texture(earth,turn*.214).rgb*vec3(.56,.6,.66);
	shoulder *= .58+.43*grit.b+.37*silt.g;
	float flecks = smoothstep(.7,.97,grit.b)*detail;
	shoulder = mix(shoulder,mineral*.83,.45*flecks);
	ALBEDO = mix(surface,shoulder,dust);
	ROUGHNESS = mix(clamp(.73+.21*grit.r-.18*polished-.24*seal-.09*repair,.34,.97),.93,dust);
	SPECULAR = .28+.16*seal;
	vec2 n = texture(chippings,chip_uv).rg*2.-1.;
	vec2 sand = texture(normal_tex,turn*.214).rg*2.-1.;
	n = mix(n*.54,vec2(.8*sand.x-.6*sand.y,.6*sand.x+.8*sand.y)*.44,dust);
	NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(n.x,0.,-n.y)*detail);
}
