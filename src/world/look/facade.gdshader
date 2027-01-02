shader_type spatial;
// The cities' blocks by day. Every block is one box with a colour: COLOR.a says what it is, as in masonry.gdshader,
// which goes on drawing them at night. Here the windows have depth, and behind the glass there are rooms.
uniform float daylight : hint_range(0.,1.) = 1.;
uniform sampler2D brick : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D brick_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D plaster : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D plaster_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grime : repeat_enable, filter_linear_mipmap;
varying vec3 pos;
varying vec3 local;	// metres from the middle of the roof
varying flat vec3 shape;
varying flat float seed;
varying vec3 facing;
varying vec3 across;	// right along the wall, in the world. A block's own matrix is only known in vertex().
varying vec3 eye;	// from the eye to here, along the box's own axes

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
// The phone renderer lights in display space: work in real light and hand back display values.
vec3 real(vec3 c) { return pow(max(c,0.),vec3(2.2)); }
vec3 shown(vec3 c) { return pow(max(c,0.),vec3(1./2.2)); }
#else
vec3 real(vec3 c) { return c; }
vec3 shown(vec3 c) { return c; }
#endif

float hash21(vec2 p) {
	vec3 v = fract(p.xyx*vec3(.103,.110,.123));
	v += dot(v,v.zxy+31.4);
	return fract((v.x+v.z)*v.y);
}

void vertex() {
	shape = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	local = (VERTEX-vec3(0.,.5,0.))*shape;
	pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	facing = NORMAL;
	seed = hash21(floor(MODEL_MATRIX[3].xz));
	across = mat3(MODEL_MATRIX)*(abs(NORMAL.x)>.5 ? vec3(0.,0.,-sign(NORMAL.x)) : vec3(sign(NORMAL.z),0.,0.))/(abs(NORMAL.x)>.5 ? shape.z : shape.x);
	vec3 way = pos-CAMERA_POSITION_WORLD;
	eye = vec3(dot(way,MODEL_MATRIX[0].xyz/shape.x),dot(way,MODEL_MATRIX[1].xyz/shape.y),dot(way,MODEL_MATRIX[2].xyz/shape.z));
}

void fragment() {
	vec3 n = normalize(facing);
	bool upright = abs(n.y)<.5;
	bool side_x = abs(n.x)>.5;
	// Right along the wall, up it, and into it.
	vec2 wall = vec2(side_x ? local.z*-sign(n.x) : local.x*sign(n.z),local.y);
	vec3 into = vec3(side_x ? eye.z*-sign(n.x) : eye.x*sign(n.z),eye.y,side_x ? -eye.x*sign(n.x) : -eye.z*sign(n.z));
	vec2 uv = upright ? wall : pos.xz;
	float away = length(VERTEX);
	float coarse = max(fwidth(wall.x),fwidth(wall.y));
	vec3 broad = texture(grime,uv*.021+seed*3.).rgb;
	vec3 patchy = texture(grime,uv*.11+seed).rgb;
	vec3 paint = pow(COLOR.rgb,vec3(1.9));
	bool hot = abs(COLOR.a-.83)<.05 || COLOR.a<.45;
	vec3 c;
	float rough = .93;
	float gloss = .25;
	vec2 bump = vec2(0.);
	if (upright && COLOR.a>.74) {
		bool fired = seed<.32;
		vec4 b = texture(brick,wall/2.44);
		vec4 s = texture(plaster,wall/3.2);
		vec3 bn = texture(brick_n,wall/2.44).rgb;
		vec3 sn = texture(plaster_n,wall/3.2).rgb;
		b.rgb = real(b.rgb);
		s.rgb = real(s.rgb);
		// Render falls off in sheets, and there is brick under it.
		float fallen = fired ? 1. : smoothstep(.66,.70,patchy.r*.55+broad.g*.45+.10*s.a);
		// Brick from three yards: red, brown and buff.
		vec3 clay = b.rgb*mix(vec3(1.),paint*3.2,.35);
		clay = mix(clay,vec3(dot(clay,vec3(.36,.40,.24)))*(seed*3.1-floor(seed*3.1)<.5 ? vec3(1.18,.98,.80) : vec3(1.42,1.22,.92)),.62);
		vec3 coat = s.rgb*mix(vec3(dot(paint,vec3(.33))),paint,.62)*1.35;
		c = mix(coat,clay,fallen);
		bump = mix((sn.rg-.5)*1.1,(bn.rg-.5)*1.7,fallen);
		rough = mix(.94,.90,fallen);
		c *= .62+.55*broad.r;

		// Three ways to set out a front: tall sashes, broad bays, and long bands of glass.
		float kind = fract(seed*7.13);
		vec2 bay = kind<.38 ? vec2(2.35,3.5) : (kind<.78 ? vec2(3.4,3.5) : vec2(4.7,3.5));
		vec2 half_ = kind<.38 ? vec2(.56,.98) : (kind<.78 ? vec2(1.06,.92) : vec2(2.10,.78));
		// The tall ones from the last years are sheer glass, a pane to every yard and a half, and whole sheets of it are gone.
		bool sheer = shape.y>24. && fract(seed*17.9)<.48;
		float sill_deep = .42;
		if (sheer) {
			bay = vec2(1.56,3.5);
			half_ = vec2(.735,1.26);
			sill_deep = .10;
			c = mix(vec3(.050,.046,.040),vec3(.030,.042,.042),step(.5,fract(seed*31.)))*(.7+1.1*patchy.r);
			fallen = 1.;
			bump = vec2(0.);
			rough = .5;
		}
		vec2 grid = wall/bay+vec2(.5,0.);
		vec2 cell = floor(grid);
		vec2 at = (fract(grid)-.5)*bay;
		at.y += .12;
		float fate = hash21(cell+seed*37.);
		float luck = hash21(cell*1.7+seed*91.+4.);
		if (sheer) fate = texture(grime,cell*vec2(.043,.071)+seed*5.).g*.75+fate*.25<.40 ? .9*step(.35,fate)+.3*step(fate,.35) : .55;
		// Keep whole windows only: none is cut by a corner or the eaves.
		float width = side_x ? shape.z : shape.x;
		float whole = step((abs(cell.x)+.5)*bay.x-.1,width*.5)*step(cell.y,-1.5);
		vec2 gap = abs(at)-half_;
		float open = max(gap.x,gap.y);
		float soft = max(coarse,.012);
		float hole = (1.-smoothstep(-soft,soft,open))*whole;
		// A floor band, a sill and a head, each with its own shade below.
		float floor_y = (fract(wall.y/3.5)-.02)*3.5;
		float band = (1.-smoothstep(.20,.20+soft,floor_y))*step(.3,kind)*(sheer ? 0. : 1.);
		c *= 1.+.16*band;
		c *= 1.-.45*smoothstep(.20,.24,floor_y)*(1.-smoothstep(.26,.48,floor_y))*step(.3,kind)*(sheer ? 0. : 1.);
		float ledge = (sheer ? 0. : whole)*(1.-smoothstep(half_.x+.10,half_.x+.10+soft,abs(at.x)));
		float sill = ledge*smoothstep(-half_.y-.20-soft,-half_.y-.20,at.y)*(1.-smoothstep(-half_.y-.02,-half_.y+soft,at.y));
		float head = ledge*smoothstep(half_.y,half_.y+soft,at.y)*(1.-smoothstep(half_.y+.24,half_.y+.24+soft,at.y));
		c = mix(c,s.rgb*vec3(.62,.58,.52)*(.7+.4*patchy.g),max(sill,head)*.85);
		float under = ledge*(1.-smoothstep(0.,.16,-half_.y-.20-at.y))*step(at.y,-half_.y-.20);
		c *= 1.-.5*under;
		// Rain runs from the ends of the sill. Fire went up from one window in four.
		float run = texture(grime,vec2(wall.x*.9,wall.y*.035+seed)).r;
		float drip = whole*(1.-smoothstep(half_.x+.02,half_.x+.30,abs(at.x)))*smoothstep(-bay.y*.5-.9,-half_.y-.2,at.y)*step(at.y,-half_.y-.2);
		c *= 1.-.50*drip*smoothstep(.38,.62,run);
		c *= 1.-.34*smoothstep(.46,.70,run)*(.4+.6*broad.b);
		vec2 below = floor(grid-vec2(0.,1.));
		float burnt = step(sheer ? 2. : .76,fate);
		float plume = burnt*whole*(1.-smoothstep(half_.x*.7,half_.x+.55,abs(at.x)+.35*(patchy.b-.5)))*smoothstep(half_.y-.3,half_.y,at.y);
		float lower = step(sheer ? 2. : .76,hash21(below+seed*37.))*step((abs(below.x)+.5)*bay.x-.1,width*.5)*step(below.y,-1.5);
		float rise = at.y+bay.y;
		plume = max(plume,lower*(1.-smoothstep(half_.x*.5,half_.x+.5,abs(at.x)+.5*(patchy.b-.5)))*(1.-smoothstep(half_.y+.6,half_.y+2.3,rise)));
		c *= 1.-.82*plume*(1.-hole);

		if (hole>0.) {
			vec3 ray = into/max(into.z,.001);	// for each metre in
			float fine = 1.-smoothstep(.10,.34,coarse);
			vec3 inside = vec3(.016,.014,.012);
			float cover = 0.;	// how much of what is seen lies in the plane of the glass
			vec3 glass = vec3(.05,.055,.05);
			vec2 deep = at;
			float jamb = 0.;
			if (fine>0.) {
				// The wall is a foot and a half thick.
				deep = at+ray.xy*sill_deep;
				vec2 out_ = abs(deep)-half_;
				jamb = step(0.,max(out_.x,out_.y));
				// A room behind it, a bay wide and a floor high.
				vec2 room = bay*.5-vec2(.12,.10);
				vec2 from_ = deep;
				if (sheer) {
					// Open floors: three panes look into each office.
					room.x = bay.x*1.5-.12;
					from_.x += (mod(cell.x,3.)-1.)*bay.x;
				}
				vec2 start = clamp(from_,-room,room);
				float length_ = 4.2+2.5*luck;
				vec2 reach = (sign(ray.xy)*room-start)/(abs(ray.xy)+1e-4)*sign(ray.xy)*sign(ray.xy);
				reach = abs(reach);
				float far = min(min(reach.x,reach.y),length_);
				vec2 end = start+ray.xy*far;
				vec3 stuff = texture(grime,vec2(end.x+end.y,far)*.21+luck*7.).rgb;
				vec3 tone = mix(vec3(.19,.17,.13),vec3(.11,.15,.13),step(.5,luck))*(.45+1.1*stuff.r);
				if (reach.y<min(reach.x,length_)) tone *= ray.y<0. ? vec3(.75,.68,.60) : vec3(1.1);
				// Daylight falls off quickly from the window, and a burnt room gives none back.
				inside = tone*mix(1.,.16,burnt)*exp(-far*.62)*(sheer ? .55 : 1.15);
				// Heaps on the floor, and something leaning at the back.
				float heap = smoothstep(.0,.35,end.y+room.y-.5*stuff.g-.15*sin(end.x*3.+luck*9.));
				inside *= mix(.45,1.,heap);
				vec3 stone_ = mix(s.rgb,vec3(.35,.31,.26),.4)*(.50+.3*patchy.g);
				inside = mix(inside,stone_*(deep.y<-half_.y ? .95 : .42),jamb);
			}
			// What is left in the frame: nothing, teeth of glass, boards, or a dusty pane.
			float grid_x = abs(fract((deep.x/half_.x+1.)*(kind<.38 ? .5 : 1.))-.5)*half_.x*(kind<.38 ? 4. : 2.);
			float bars = 1.-smoothstep(.035,.035+soft,min(grid_x,min(abs(deep.y-half_.y*.25),min(half_.x-abs(deep.x),half_.y-abs(deep.y)))));
			bars *= step(fate,.62)*(1.-jamb)*(sheer ? 0. : 1.);
			float crazed = texture(grime,deep*.33+luck*5.).g+.55*length(deep/half_)-.25;
			if (fate<.16) {
				float plank = fract(deep.y*3.1+luck+.10*deep.x*(luck-.5));
				float gone = step(.80,hash21(vec2(floor(deep.y*3.1+luck+.10*deep.x*(luck-.5)),luck*50.)));
				cover = (1.-gone)*step(.07,plank);
				glass = vec3(.20,.155,.105)*(.45+.8*texture(grime,vec2(deep.x*.15,deep.y*1.9)+luck).r);
			} else if (fate<.50) {
				cover = step(.56,crazed)*.72;
				glass = vec3(.055,.060,.055)*(.7+.9*patchy.r)*(sheer ? .6 : 1.);
			} else if (fate<.60) {
				cover = sheer ? .93 : .80;
				glass = vec3(.050,.056,.052)*(.5+1.1*patchy.g);
				if (sheer) {
					// Dust on the glass, thicker low in each pane, with the day on it at a slant.
					float film = smoothstep(.35,.75,patchy.g*.6+.4*run)*(.6+.4*smoothstep(half_.y,-half_.y,deep.y));
					glass = mix(mix(vec3(.050,.040,.028),vec3(.026,.046,.048),step(.5,fract(seed*31.)))*(.45+.35*luck),vec3(.14,.12,.095),film*.20);
				}
			}
			cover *= 1.-jamb;
			inside = mix(inside,glass,cover);
			inside = mix(inside,vec3(.085,.060,.042)*(.6+.7*patchy.b),bars*fine);
			inside = mix(mix(vec3(.030,.028,.025),glass,.35*step(fate,.6)),inside,fine);
			c = mix(c,inside,hole);
			float pane = hole*cover*step(.16,fate);
			rough = mix(mix(rough,.95,hole),sheer ? .07+.22*patchy.g : .22,pane);
			gloss = mix(mix(gloss,.05,hole),sheer ? .85 : .55,pane);
			bump *= 1.-hole;
		}
	} else if (COLOR.a<.2) {
		c = paint*.5;
	} else {
		// Roofs, trim and iron.
		vec4 s = texture(plaster,uv/3.2);
		s.rgb = real(s.rgb);
		c = mix(paint*1.5,s.rgb*dot(paint,vec3(.5)),.35)*(.55+.6*broad.r);
		float rust = smoothstep(.50,.72,patchy.g+.2*broad.b);
		c = mix(c,vec3(.17,.075,.035)*(.6+.8*patchy.r),rust*.45*step(COLOR.a,.645));
		bump = (texture(plaster_n,uv/3.2).rg-.5)*.9;
	}
	if (hot) {
		// Moss and a sick light where the fallout settled.
		float damp = smoothstep(.48,.72,patchy.b+.3*broad.g);
		c = mix(c,vec3(.055,.085,.030)*(.6+.9*patchy.r),damp*.55);
	}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Lighting in display space drives warm walls to orange in full sun.
	c = mix(c,vec3(dot(c,vec3(.33)))*vec3(1.13,1.,.86),.58);
#endif
	// Dust lies on every ledge and roof, and pales what is far away.
	float top = smoothstep(.5,.9,n.y);
	c = mix(c,vec3(.245,.190,.130)*(.7+.5*patchy.r),top*.55);
	ALBEDO = shown(clamp(c,0.,.85));
	ROUGHNESS = rough;
	SPECULAR = gloss;
	METALLIC = 0.;
	if (upright) {
		float keep = 1.-smoothstep(30.,110.,away);
		NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*(normalize(across)*bump.x+vec3(0.,bump.y,0.))*keep);
	}
}
