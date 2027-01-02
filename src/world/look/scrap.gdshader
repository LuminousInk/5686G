shader_type spatial;
render_mode cull_disabled;
global uniform float look_dark;	// the story's night: see looks.gd
// Everything in scrap.glb, and the game's own trucks when they are wrecks. UV is metres, u along the grain.
// COLOR is the paint, its alpha (times 15) what it is on: 1 bare iron, 2 painted iron, 3 timber, 4 rubber, 5 bone,
// 6 hung cloth, 7 stone, 8 wire, 9 sacking, 10 slag and poured metal, 11 neon, 12 ground burnt to glass,
// 13 a washed window with a lit room behind it, 14 a neon sign somebody looks after.
uniform sampler2D metal : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D metal_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wood : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wood_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float stone_metres = 1.11;
uniform sampler2D stone_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grime : repeat_enable, filter_linear_mipmap;
uniform sampler2D atlas : source_color, filter_linear;
uniform bool wreck;
uniform float rust = 1.;
uniform float streaks = 0.;
uniform float dust = 1.;	// how much of it lies about: less under a roof
uniform float upkeep = 0.;	// how well the people here look after their paint: 1 is a fair job, 2 the best
uniform float ruddy = 1.;	// how bright fresh rust is here
uniform float floor_y = -12.;
uniform bool loose = false;	// every piece stands on ground of its own
varying vec3 world;
varying vec3 axis;
varying vec3 local;
varying float self_id;
varying flat float foot;
varying vec3 facing;

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
vec3 real(vec3 c) { return pow(max(c,0.),vec3(2.2)); }
vec3 shown(vec3 c) { return pow(max(c,0.),vec3(1./2.2)); }
#else
vec3 real(vec3 c) { return c; }
vec3 shown(vec3 c) { return c; }
#endif

void vertex() {
	local = VERTEX;
	facing = NORMAL;
	self_id = fract(sin(dot(MODEL_MATRIX[3].xz,vec2(12.9898,78.233)))*437.58);
	if (!wreck && int(round(COLOR.a*15.))==6) {
		// Cloth stirs more the further it hangs.
		float sway = UV.y*UV.y*.035;
		VERTEX += NORMAL*sway*(sin(TIME*1.7+self_id*9.+UV.x*2.)+.5*sin(TIME*3.9+UV.y*3.+self_id*20.));
	}
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	foot = loose ? MODEL_MATRIX[3].y : floor_y;
	axis = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment() {
	int kind = wreck ? 2 : int(round(COLOR.a*15.));
	vec3 paint = pow(COLOR.rgb,vec3(2.2));
	vec2 uv = UV+vec2(self_id*3.1,self_id*5.7);
	vec3 n0 = normalize(axis)*(FRONT_FACING ? 1. : -1.);
	vec3 drift;
	vec3 along, up;
	if (wreck) {
		paint = real(texture(atlas,UV).rgb);
		vec3 a = abs(normalize(cross(dFdx(local),dFdy(local))));
		uv = a.y>max(a.x,a.z) ? local.xz : (a.x>a.z ? vec2(local.z,-local.y) : vec2(local.x,-local.y));
		uv += self_id*7.;
	} else if (loose && kind<=2) {
		// Seen from every distance, a thinned shell would smear a map that was laid on the whole one.
		vec3 a = abs(facing);
		uv = a.y>max(a.x,a.z) ? local.xz : (a.x>a.z ? vec2(local.z,-local.y) : vec2(local.x,-local.y));
		uv += self_id*7.;
	}
	// The way u and v run over the surface.
	vec3 px = dFdx(world), py = dFdy(world);
	vec2 tx = dFdx(uv), ty = dFdy(uv);
	float det = tx.x*ty.y-tx.y*ty.x;
	along = (px*ty.y-py*tx.y)*sign(det);
	up = (py*tx.x-px*ty.x)*sign(det);
	float span = max(dot(along,along),dot(up,up));
	float k = span>0. ? inversesqrt(span) : 0.;
	along *= k;
	up *= k;
	drift = texture(grime,uv*.13+.11).rgb;
	vec3 broad = texture(grime,world.xz*.031+world.y*.05).rgb;
	vec3 colour = paint;
	vec2 bump = vec2(0.);
	float rough = .9;
	float gloss = .4;
	float shine = 0.;
	float silt = .72;
	if (kind<=2 || kind==8) {
		vec4 m = texture(metal,uv*.62);
		m.rgb = real(m.rgb);
		vec4 mn = texture(metal_n,uv*.62);
		// Rust comes in crusts of dark scale and fresh orange.
		vec3 red = mix(vec3(.085,.038,.022),vec3(.265,.098,.036)*ruddy,smoothstep(.25,.75,drift.r*.6+m.a*.5));
		red = mix(red,m.rgb,(1.-mn.a)*.7)*(.75+.5*drift.g);
		if (kind==2) {
			float hold = wreck ? mix(1.,smoothstep(.34,.56,drift.r*.5+broad.g*.35+mn.a*.18),rust) : mix(mn.a*smoothstep(.24,.50,drift.b+mn.a*.22),1.,min(upkeep,1.)*smoothstep(.10,.30,drift.b+mn.a*.10+max(upkeep-1.,0.)*.2));
			// Washed every night, enamel is one colour from edge to edge.
			vec3 body = mix(m.rgb,vec3(.55),clamp(upkeep-1.,0.,1.)*.8);
			vec3 coat = body/.56*mix(paint,vec3(dot(paint,vec3(.33)))*vec3(1.1,1.,.88),wreck ? .55 : .22)*(wreck ? .62 : 1.);
			colour = mix(red,coat,hold);
			rough = mix(.92,mn.b,hold);
		} else {
			colour = mix(red,paint,.18);
			rough = kind==8 ? .55 : .90;
			shine = kind==8 ? .6 : 0.;
		}
		bump = (mn.rg-.5)*2.4;
	} else if (kind==3) {
		vec4 w = texture(wood,uv*.5);
		vec4 wn = texture(wood_n,uv*.5);
		w.rgb = real(w.rgb);
		colour = w.rgb*mix(vec3(1.),paint/vec3(.13,.095,.06),.45)*(.62+.5*drift.g);
		// End grain is darker.
		bump = (wn.rg-.5)*2.;
		rough = wn.b;
		gloss = .3;
	} else if (kind==4) {
		colour = mix(vec3(.018,.017,.016),vec3(.12,.098,.072),smoothstep(.35,.75,drift.g)*.55);
		rough = .88;
		gloss = .35;
	} else if (kind==5) {
		float stain = smoothstep(.30,.70,drift.r*.6+broad.g*.4);
		float fine = texture(grime,uv*1.3).g;
		colour = mix(paint*.95,vec3(.20,.125,.065),stain*.65)*(.70+.5*fine);
		float seam = texture(grime,uv*3.1).r;
		bump = (texture(grime,uv*3.1+.01).rg-vec2(seam,texture(grime,uv*3.1).g))*3.;
		rough = .78;
	} else if (kind==11) {
		// Neon that still has power: one tube in six is dead, one in six stutters.
		float luck = fract(sin(floor(local.x*1.7)*12.99+floor(local.y*1.3)*78.2+self_id*31.)*437.58);
		float on = luck<.16 ? 0. : (luck<.32 ? step(.35,fract(sin(floor(TIME*11.+luck*90.)*91.7)*437.5)) : 1.);
		colour = paint*.25;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		EMISSION = pow(paint,vec3(.45))*on;
#else
		EMISSION = paint*on*2.2;
#endif
		rough = .3;
		silt = 0.;
	} else if (kind==14) {
		// The whole sign hums, and now and then it drops out together for a blink.
		float beat = floor(TIME*14.);
		float on = .90+.10*sin(TIME*23.+self_id*9.);
		on *= step(.93,fract(sin(floor(TIME*.31+self_id*7.)*51.3)*437.5))>0. ? step(.45,fract(sin(beat*91.7)*437.5)) : 1.;
		colour = paint*.25;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		EMISSION = pow(paint,vec3(.45))*on;
#else
		EMISSION = paint*on*2.4;
#endif
		rough = .3;
		silt = 0.;
	} else if (kind==13) {
		// Rooms four metres wide and a storey high, drawn where the eye's line through the pane meets their walls.
		colour = vec3(.010,.014,.016);
		vec3 lit = paint*.16;
		if (abs(n0.y)<.3) {
			vec3 into = normalize(world-CAMERA_POSITION_WORLD);
			vec3 side = normalize(cross(vec3(0.,1.,0.),n0));
			vec3 d = vec3(dot(into,side),into.y,max(-dot(into,n0),.02));
			vec2 cell = vec2(dot(world,side)/4.,local.y/3.2);
			float room = fract(sin(dot(floor(cell),vec2(12.99,78.23))+self_id*40.)*437.58);
			vec2 at = (fract(cell)-.5)*vec2(4.,3.2);
			vec3 t = vec3((2.-at.x*sign(d.x))/max(abs(d.x),.001),(1.6-at.y*sign(d.y))/max(abs(d.y),.001),4.5/d.z);
			float near = min(t.x,min(t.y,t.z));
			vec3 hit = vec3(at,0.)+d*near;
			float deep = clamp(hit.z/4.5,0.,1.);
			float shade = .62-.20*deep;
			if (near==t.y) {
				// Tubes along the ceiling, and their gleam on a waxed floor.
				float strip = smoothstep(.34,.24,abs(abs(hit.x)-.9))*step(.3,fract(hit.z*.45));
				shade = d.y>0. ? .45+2.2*strip : .34+.35*strip*(1.-deep);
			} else {
				// A bench and its cabinets along the walls, and the machines on it.
				float run = near==t.z ? hit.x : hit.z;
				float unit = fract(sin(floor(run*1.6+room*9.)*17.3)*437.5);
				float height = -.75+.9*unit*step(.35,unit);
				shade *= hit.y<height ? .28+.25*unit : 1.;
				shade += step(.72,unit)*smoothstep(.05,.03,abs(hit.y-height+.22))*.9;
			}
			lit = paint*shade*(room<.14 ? .07 : 1.)*(room>.92 ? step(.3,fract(sin(floor(TIME*9.+room*60.)*91.7)*437.5)) : 1.);
		}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		EMISSION = pow(clamp(lit*.9,0.,1.),vec3(1./2.2))*.62;
#else
		EMISSION = lit*.55;
#endif
		rough = .05;
		gloss = .85;
		silt = .12;
	} else if (kind==6 || kind==9) {
		vec2 thread = uv*(kind==9 ? 190. : 620.);
		float close_up = 1.-smoothstep(1.,kind==9 ? 9. : 5.,length(VERTEX));
		colour = mix(paint,vec3(dot(paint,vec3(.33)))*vec3(1.2,1.08,.90),.30)*(.55+.75*drift.g);
		colour *= mix(1.,.45,smoothstep(.55,.80,drift.b+.25*drift.r));
		colour *= 1.-close_up*.30*(.5+.5*sin(thread.x)*sin(thread.y));
		if (kind==9) { colour *= 1.45; }
		rough = .97;
		gloss = .12;
		if (kind==6) { BACKLIGHT = shown(colour*.5); }
	} else if (kind==10) {
		// Slag and poured metal. The paint's green says how hot it is: dull crust with fire in the cracks, up to a bright bath.
		float heat = paint.g;
		float plate_a = texture(grime,uv*.33+vec2(TIME*.0011,0.)).r;
		float plate_b = texture(grime,uv*1.1+.4).g;
		float crack = 1.-smoothstep(.0,.055+.10*heat,abs(plate_a-.5)*(.6+plate_b));
		float bath = smoothstep(.30,.60,heat)*smoothstep(.25,.55,plate_a*.5+plate_b*.5);
		float live = clamp(max(crack*smoothstep(.01,.14,heat),bath),0.,1.);
		float dying = smoothstep(.25,.62,texture(grime,world.xz*.11).b);
		live *= mix(.25,1.,max(dying,bath));
		live *= .88+.12*sin(TIME*1.3+plate_b*17.);
		colour = mix(vec3(.030,.026,.024),vec3(.085,.066,.055),plate_b)*(1.-.8*live);
		vec3 fire = mix(vec3(.95,.10,.008),vec3(1.,.50,.10),smoothstep(.45,1.,live))*live;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		EMISSION = pow(clamp(fire*1.2,0.,1.),vec3(1./2.2));
#else
		EMISSION = fire*1.05;
#endif
		bump = (texture(grime,uv*1.1+.41).rg-vec2(texture(grime,uv*1.1+.4).r,plate_b))*3.;
		rough = .82;
		silt = 0.;
	} else if (kind==12) {
		// Ground that ran like wax and set: bottle glass, cloudy in bands, with a sick light far down in a few long cracks.
		float band = texture(grime,vec2(uv.x*.23,uv.y*.045)).g;
		float vein = smoothstep(.013,.0,abs(texture(grime,uv*.083+.2).r-.5))*smoothstep(.50,.72,broad.g);
		colour = mix(paint*.22,paint*.85+vec3(.008,.022,.014),band*band);
		colour = mix(colour,vec3(.05,.055,.045),smoothstep(.62,.85,drift.r)*.35);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		EMISSION = pow(vec3(.16,.62,.10)*vein*.22,vec3(1./2.2));
#else
		EMISSION = vec3(.16,.62,.10)*vein*.35;
#endif
		bump = vec2(texture(grime,uv*.31+.02).r-texture(grime,uv*.31).r,texture(grime,uv*.31+.05).g-.5)*.5;
		rough = .07+.22*drift.g*drift.g;
		gloss = .9;
		silt = .10;
	} else {
		vec4 s = texture(stone,uv/stone_metres);
		vec4 sn = texture(stone_n,uv/stone_metres);
		s.rgb = real(s.rgb);
		colour = mix(paint,s.rgb,.35)*(.62+.35*drift.g+.25*s.a);
		if (streaks>0.) {
			// Years of rain and furnace smoke down a tall face.
			float run = texture(grime,vec2((world.x+world.z)*.34,world.y*.02)).r*.65+broad.g*.5;
			float reek = smoothstep(.40,.72,run)*(.55+.45*smoothstep(2.,14.,world.y-foot));
			colour *= mix(vec3(1.),vec3(.50,.45,.39),reek*streaks);
		}
		bump = (sn.rg-.5)*2.4;
		rough = .93;
	}
	// Mud and splash near the ground, silt on whatever faces up.
	float above = world.y-foot;
	float low = smoothstep(1.3,.05,above+(drift.r-.5)*.9)*(kind==4 ? .45 : 1.);
	colour = mix(colour,colour*.45+vec3(.070,.046,.026),low*.60);
	float top = smoothstep(.50,.95,n0.y)*(.35+.65*smoothstep(.3,.7,drift.g));
	colour = mix(colour,vec3(.245,.178,.112)*(.8+.35*drift.b),top*silt*dust*(kind==8 ? 0. : .8));
	rough = mix(rough,.96,top*.8*dust);
	bump *= 1.-.5*top;
	vec3 n = normalize(n0+along*bump.x*.9+up*bump.y*.9);
	NORMAL = normalize((VIEW_MATRIX*vec4(n,0.)).xyz);
	ALBEDO = shown(clamp(colour,0.,.9));
	ALBEDO *= look_dark;
	ROUGHNESS = clamp(rough,.05,1.);
	SPECULAR = gloss;
	METALLIC = shine;
}
