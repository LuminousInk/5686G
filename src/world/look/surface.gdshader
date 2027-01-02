shader_type spatial;
// Brick, painted plaster, painted iron, glass and cloth for the city kits, in real metres.
// The kit's own colour stays the paint. Its alpha says what the paint is on (see gate_look.gd).
uniform sampler2D skin : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D metal : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D metal_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grime : repeat_enable, filter_linear_mipmap;
uniform bool brick;
uniform bool boxed = true;
uniform bool drum;
uniform float metres = 3.2;
varying vec3 world;
varying vec3 axis;
varying vec3 local;
varying flat vec3 size;
varying flat mat3 sides;
varying flat float self_id;
varying flat int kind;

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
// The phone renderer lights in display space: read maps to real light, work there, hand back display values.
vec3 real(vec3 c) { return pow(max(c,0.),vec3(2.2)); }
vec3 shown(vec3 c) { return pow(max(c,0.),vec3(1./2.2)); }
#else
vec3 real(vec3 c) { return c; }
vec3 shown(vec3 c) { return c; }
#endif

float hash(vec2 p) {
	vec3 h = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	h += dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	size = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	local = VERTEX*size;
	sides = mat3(normalize(MODEL_MATRIX[0].xyz),normalize(MODEL_MATRIX[1].xyz),normalize(MODEL_MATRIX[2].xyz));
	self_id = hash(floor(MODEL_MATRIX[3].xz*7.)+MODEL_MATRIX[3].y*3.);
	kind = brick ? 0 : int(round(COLOR.a*8.));
}

void fragment() {
	vec3 n0 = normalize(axis);
	vec3 a = abs(n0);
	// Lay the map flat on the face that is nearest, in metres.
	vec3 along, up;
	vec2 uv;
	if (drum && a.y<.7) {
		vec3 out_n = normalize(vec3(n0.x,0.,n0.z));
		float turn = atan(local.z,local.x);
		float turn_b = atan(-local.z,-local.x);
		// Two cuts on opposite sides, so neither seam shows.
		float around = fwidth(turn)<fwidth(turn_b)+.0001 ? turn : turn_b+PI;
		uv = vec2(around*size.x*.5,-world.y);
		along = normalize(vec3(-out_n.z,0.,out_n.x));
		up = vec3(0.,1.,0.);
	} else if (a.y>max(a.x,a.z)) {
		uv = world.xz;
		along = vec3(1.,0.,0.);
		up = vec3(0.,0.,-1.);
	} else if (a.x>a.z) {
		uv = vec2(world.z,-world.y);
		along = vec3(0.,0.,1.);
		up = vec3(0.,1.,0.);
	} else {
		uv = vec2(world.x,-world.y);
		along = vec3(1.,0.,0.);
		up = vec3(0.,1.,0.);
	}
	// Each block starts at its own place in the map. Bricks still meet: whole stretchers, whole pairs of courses.
	vec2 shift = brick ? vec2(0.) : vec2(hash(vec2(self_id,3.)),hash(vec2(self_id,7.)))*metres;
	vec2 at = uv+shift;
	float far = length(VERTEX);
	vec3 paint = pow(COLOR.rgb,vec3(2.2));
	vec3 broad = texture(grime,uv*.021+.37).rgb;
	vec3 drift = texture(grime,uv*.083+.11).rgb;
	float runs = texture(grime,uv*vec2(.55,.035)+broad.r*.05).g;
	vec3 colour;
	vec3 bump;
	float rough;
	float shine = 0.;
	float gloss = .5;
	float height = local.y+size.y*.5;
	bool tall = size.y>3.;
	// Metres in from each pair of faces. One is 0 on any face, so the middle one is how far off the nearest corner is.
	vec3 in_from = size*.5-abs(local);
	float off = max(min(in_from.x,in_from.y),min(max(in_from.x,in_from.y),in_from.z));
	float px = fwidth(off)+.00001;
	if (kind==2) {
		// Window: panes of old glass, each set at its own small angle, some gone.
		vec2 pane = uv/vec2(.68,.58);
		vec2 cell = floor(pane);
		vec2 in_pane = fract(pane)-.5;
		float id = hash(cell+self_id*17.);
		vec2 tilt = (vec2(hash(cell+3.),hash(cell+9.))-.5)*.05;
		float film = clamp(.25+drift.g*.5+(broad.b-.5)*.5+.45*smoothstep(-.1,.5,in_pane.y),0.,1.);
		// Thrown stones leave a star of shards, or nothing at all.
		vec2 struck = in_pane-(vec2(hash(cell+5.),hash(cell+8.))-.5)*.5;
		float ray = texture(grime,vec2(atan(struck.y,struck.x)*.9+id*7.,id)).r;
		float hole = id<.72 ? 9. : length(struck)-(id-.66)*(.55+1.5*ray);
		float gone = 1.-smoothstep(-.01,.01,hole);
		float crack = id<.60 ? 0. : smoothstep(.06,.0,abs(fract(ray*9.)-.5))*smoothstep(.5,.1,hole)*.5;
		float putty = smoothstep(.455,.475,max(abs(in_pane.x),abs(in_pane.y)));
		colour = mix(vec3(.010,.012,.012),vec3(.21,.175,.135),film*.24*(1.-gone));
		colour = mix(colour,vec3(.32),crack*(1.-gone));
		colour = mix(colour,vec3(.085,.060,.045)*(.6+.8*drift.r),putty);
		rough = mix(mix(.05+film*.18,1.,gone),.9,putty);
		gloss = mix(mix(.80,.0,gone),.3,putty);
		bump = vec3(tilt+(texture(metal_n,uv*.11).rg-.5)*.02,1.);
	} else if (kind==1 || kind==4) {
		vec4 m = texture(metal,at/2.);
		m.rgb = real(m.rgb);
		vec4 mn = texture(metal_n,at/2.);
		// Signs keep more of their enamel than posts do.
		float keep = mn.a;
		float corner = 1.-smoothstep(.0,.035,off+(drift.r-.5)*.03);
		keep *= 1.-corner*clamp(.02/px,0.,1.)*.85;
		float held = clamp(keep,0.,1.);
		vec3 coat = m.rgb/.56*mix(paint,vec3(dot(paint,vec3(.33)))*vec3(1.05,1.,.93),.42)*(.62+.45*drift.g);
		vec3 rust = mix(m.rgb,vec3(.17,.066,.030),corner*.6);
		colour = mix(rust,coat,held);
		rough = mix(.90,mn.b,held);
		gloss = .45;
		bump = vec3((mn.rg-.5)*2.,1.);
	} else if (kind==3) {
		// Faded cloth.
		vec2 weave = uv*vec2(900.,900.);
		float close_up = 1.-smoothstep(1.,7.,far);
		float fold = texture(grime,at*vec2(.9,.16)).r;
		colour = mix(paint,vec3(dot(paint,vec3(.33)))*vec3(1.25,1.12,.92),.70)*(.34+.50*fold)*(.55+.6*drift.g);
		colour *= 1.-close_up*.18*(.5+.5*sin(weave.x)*sin(weave.y));
		rough = .96;
		gloss = .15;
		BACKLIGHT = shown(colour*.55);
		bump = vec3((texture(grime,at*vec2(.9,.16)+.02).r-fold)*9.,0.,1.);
	} else if (brick) {
		vec4 b = texture(skin,at/metres);
		vec4 bn = texture(skin_n,at/metres);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
		// The same bond, a quarter of a wall away, hides the repeat.
		vec2 other = (at+vec2(metres*5./12.,metres*14./36.))/metres;
		float swap = smoothstep(.46,.54,broad.g+.25*(drift.r-.5));
		b = mix(b,texture(skin,other),swap);
		bn = mix(bn,texture(skin_n,other),swap);
#endif
		b.rgb = real(b.rgb);
		colour = b.rgb*(.80+.42*broad.r)*mix(vec3(1.),paint/vec3(.47,.13,.055),.20);
		rough = bn.b;
		gloss = .35;
		bump = vec3((bn.rg-.5)*2.,1.);
	} else {
		vec4 p = texture(skin,at/metres);
		vec4 pn = texture(skin_n,at/metres);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
		vec2 turned = vec2(.819*at.x-.574*at.y,.574*at.x+.819*at.y)/metres*.77;
		float swap = smoothstep(.45,.55,drift.b);
		p = mix(p,texture(skin,turned),swap);
		pn = mix(pn,texture(skin_n,turned),swap);
#endif
		p.rgb = real(p.rgb);
		// Paint holds in some stretches and lets go in others.
		float hold = smoothstep(.30,.62,broad.b*.6+drift.g*.4);
		vec3 sound = vec3(.55,.518,.452)*(.93+.14*drift.r);
		p.rgb = mix(p.rgb,sound,hold*(1.-pn.a));
		pn.a = mix(pn.a,1.,hold);
		float grey = dot(paint,vec3(.33));
		float hue = max(paint.r,max(paint.g,paint.b))-min(paint.r,min(paint.g,paint.b));
		// Strong colours on masonry are fired clay, not paint: darker and duller.
		vec3 tint = mix(paint,vec3(grey),.30)*mix(1.,.62,smoothstep(.30,.45,hue));
		colour = mix(p.rgb,p.rgb/vec3(.545,.512,.45)*min(tint,vec3(.70)),pn.a);
		rough = pn.b;
		gloss = .40;
		bump = vec3((pn.rg-.5)*2.,1.);
	}
	if (kind==0 || kind==8) {
		// Years of fires: soot climbs the masonry and hangs under every edge.
		float soot = smoothstep(.25,.80,broad.g*.55+runs*.45+(drift.b-.5)*.3);
		colour *= mix(vec3(.80,.76,.70),vec3(.30,.26,.22),soot*(kind==8 ? .85 : .55));
		if (size.y<1. && kind==8) { colour *= .7; }
	}
	if (kind!=2 && kind!=3) {
		// Rain carries soot down from every ledge. It fades with the drop and breaks into runs.
		float wall = smoothstep(.5,.2,a.y);
		float drop = tall ? size.y*.5-local.y : 9.;
		float streak = wall*smoothstep(3.6,.0,drop)*smoothstep(.34,.72,runs);
		colour *= mix(vec3(1.),vec3(.50,.47,.44),streak*.62);
		// Mud splashed up and damp held near the ground.
		float low = wall*(tall ? smoothstep(2.3,.7,height+(drift.r-.5)*1.3) : 0.);
		colour = mix(colour,colour*.55+vec3(.060,.040,.024),low*.62);
		// Silt on whatever faces up.
		float top = smoothstep(.55,.95,n0.y)*(.35+.65*smoothstep(.3,.7,drift.g));
		colour = mix(colour,vec3(.285,.212,.140)*(.85+.3*drift.b),top*.72);
		rough = mix(rough,.95,top*.8);
		bump.xy *= 1.-.5*top;
	}
	if (boxed) {
		// Struck corners: the light rolls round them and the face is worn there.
		vec3 next = vec3(equal(in_from,vec3(off)))*sign(local);
		float band = min(.030,min(size.x,min(size.y,size.z))*.16);
		float rolled = clamp(1.-off/max(band,.0001),0.,1.)*clamp(band/px,0.,1.);
		n0 = normalize(n0+sides*next*rolled*rolled*.9);
		if (kind==0 || kind==8) {
			float chip = (1.-smoothstep(.0,.055,off+(drift.r-.45)*.10))*clamp(.05/px,0.,1.);
			colour = mix(colour,colour*.72+vec3(.10,.088,.070),chip*.7);
		}
	}
	vec3 n = normalize(n0+along*bump.x*1.15+up*bump.y*1.15);
	NORMAL = normalize((VIEW_MATRIX*vec4(n,0.)).xyz);
	ALBEDO = shown(clamp(colour,0.,.9));
	ROUGHNESS = clamp(rough,.05,1.);
	SPECULAR = gloss;
	METALLIC = shine;
}
