shader_type spatial;
render_mode cull_disabled;

// UV.x is signed distance from the road centre. UV.y is chainage along the
// draped spline, so wheel wear follows bends and never resets at cell seams.
uniform float road_radius = 8.;
// Only the streamed highway ribbons carry a gravel shoulder outside the lip.
uniform bool graded_verge = false;
uniform sampler2D wear : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D flint : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D earth : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D chippings : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
// 0 keeps the project finish, 1 countryside, 2 Temple, 3 divided highway.
// The private images are UV transfers from the original Drive meshes.
uniform int road_style = 0;
uniform sampler2D road_deck : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float road_south_z = -30000.;
uniform float road_access_x = -30000.;
varying vec2 ground;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.)).xz;
}

float variation(vec2 id) {
	vec3 p = fract(id.xyx * vec3(.1031, .1030, .0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

// Chainage stays continuous even where the streamer splits a bend.
// Keep the footprint derivatives in metres across atlas and chunk seams.
vec3 module_colour(vec2 lane, vec2 dx, vec2 dy, float section) {
	float tile = floor(variation(vec2(section,2.31))*(road_style==2 ? 3. : 4.));
	vec2 cell = vec2(mod(tile,2.),floor(tile*.5));
	vec2 at = vec2(lane.x-section,lane.y);
	if (variation(vec2(section,13.))>.5) at = 1.-at;
	return textureGrad(road_deck,(cell+clamp(at,.003,.997))*.5,dx*.5,dy*.5).rgb;
}

vec3 source_surface(vec2 lane, vec2 dx, vec2 dy) {
	if (road_style==3) {
		return textureGrad(road_deck,vec2(lane.x,clamp(lane.y,.002,.998)),dx,dy).rgb;
	}
	float section = floor(lane.x);
	vec3 result = module_colour(lane,dx,dy,section);
	float gap = fract(lane.x)-.5;
	if (abs(gap)>.474) {
		vec3 next = module_colour(lane,dx,dy,section+sign(gap));
		result = mix(result,next,.5*smoothstep(.474,.5,abs(gap)));
	}
	if (road_style==2) {
		// Avenue B owns both intersection squares. The side streets terminate
		// at its edges. The last atlas quadrant is Road4Way01Free.
		vec2 corner = ground-vec2(ground.x<167. ? 150. : 184.,80.);
		float radius = max(abs(corner.x),abs(corner.y));
		if (radius<4.7) {
			vec3 junction = textureGrad(road_deck,.75+corner/18.8,dx*.74,dy*.74).rgb;
			result = mix(result,junction,1.-smoothstep(4.12,4.7,radius));
		}
	}
	return result;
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
	vec2 soil_uv = graded_verge ? ground*.157 : turn*.214;
	vec3 shoulder = texture(earth,soil_uv).rgb*vec3(.56,.6,.66);
	shoulder *= .58+.43*grit.b+.37*silt.g;
	float flecks = smoothstep(.7,.97,grit.b)*detail;
	shoulder = mix(shoulder,mineral*.83,.45*flecks);
	// Use the source deck all the way out to the existing gravel lip. Keep
	// the local wear and dust response, and leave the original physics intact.
	vec2 deck_uv = vec2(UV.y/(road_style==3 ? 29.24 : 16.65),.5+UV.x/(2.*road_radius));
	vec2 dx = dFdx(deck_uv);
	vec2 dy = dFdy(deck_uv);
	if (road_style!=0 && margin>=0. && ground.y>=road_south_z && ground.x>=road_access_x) {
		float fade = smoothstep(road_south_z,road_south_z+4.,ground.y)
			* smoothstep(road_access_x,road_access_x+2.,ground.x);
		vec3 deck = source_surface(deck_uv,dx,dy);
		float tone = (road_style==3 ? .62 : .80)*(.68+.3*grit.g+.32*broad.g+.14*silt.b);
		deck *= tone*(1.-.27*polished)*(1.-.39*crack);
		// Respect the alignment of the worn lane paint in the source.
		float strength = road_style==3 ? .44 : .27;
		if (road_style==2 && abs(ground.y-80.)<4.7 &&
			min(abs(ground.x-150.),abs(ground.x-184.))<4.7) strength = 0.;
		deck = mix(deck,pow(COLOR.rgb,vec3(2.2)),paint*strength);
		surface = mix(surface,deck,fade);
		if (road_style==2) dust *= .36;
		seal *= 1.-fade;
		repair *= 1.-fade;
	}
	if (graded_verge) {
		// Feather the last handspan of tar into crushed caliche. The outside
		// strip is always mineral, even where the drift mask retreats.
		dust = max(dust,1.-smoothstep(0.,.18+.17*grit.b,margin));
		float toe = smoothstep(.22,1.08,-margin+.29*(grit.b-.5)+.21*(silt.r-.5));
		float crust = smoothstep(.38,.83,grit.b+.22*silt.r);
		vec3 lime = vec3(.235,.177,.112)*(.57+.48*grit.g+.29*broad.r);
		shoulder = mix(shoulder,lime,.46*crust);
		// Darker eroded soil at the foot and a shaded bridge fascia.
		shoulder *= mix(vec3(1.),vec3(.51,.56,.62),toe);
		shoulder *= .51+.49*smoothstep(.18,.76,abs((mat3(INV_VIEW_MATRIX)*NORMAL).y));
	}
	ALBEDO = mix(surface,shoulder,dust);
	ROUGHNESS = mix(clamp(.73+.21*grit.r-.18*polished-.24*seal-.09*repair,.34,.97),.93,dust);
	SPECULAR = .28+.16*seal*(graded_verge ? 1.-dust : 1.);
	vec2 n = texture(chippings,chip_uv).rg*2.-1.;
	vec2 sand = texture(normal_tex,soil_uv).rg*2.-1.;
	if (!graded_verge) sand = vec2(.8*sand.x-.6*sand.y,.6*sand.x+.8*sand.y);
	n = mix(n*.54,sand*.44,dust);
	NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(n.x,0.,-n.y)*detail);
}
