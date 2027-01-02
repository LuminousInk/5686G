global uniform float look_dark;	// the story's night: see looks.gd
uniform sampler2D gate_road : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gate_road_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gate_soil : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gate_soil_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gate_grime : repeat_enable, filter_linear_mipmap;
uniform float gate_half = 9.;
uniform float gate_cars = 1.;
uniform float gate_wash = 1.;
uniform vec3 gate_burn = vec3(1.);
uniform vec4 gate_area = vec4(-2614.,-5923.,110.,170.);
// Open country, wherever no place has its own ground: 1 while it is drawn, and the colours of its earth and its dry grass.
uniform float land = 0.;
uniform vec3 land_burn = vec3(1.);
uniform vec3 land_straw = vec3(.42,.34,.19);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
// The phone renderer lights in display space: read maps to real light, work there, hand back display values.
vec3 real(vec3 c) { return pow(max(c,0.),vec3(2.2)); }
vec3 shown(vec3 c) { return pow(max(c,0.),vec3(1./2.2)); }
#else
vec3 real(vec3 c) { return c; }
vec3 shown(vec3 c) { return c; }
#endif

//---
	{
		// An old road through the gate, with dry ground drifting in from both sides.
		vec2 from = v_vertex.xz-gate_area.xy;
		// No green grows within sight of the place.
		vec3 before_ = ALBEDO;
		vec3 dead = real(ALBEDO);
		dead = mix(dead,vec3(dot(dead,vec3(.3,.5,.2)))*vec3(1.30,1.,.68),.88);
		ALBEDO = mix(ALBEDO,shown(dead)*look_dark,max(land,1.-smoothstep(700.,1100.,length(from))));
		// Where the ground glows, it does so through its cracks, not as a lit lawn.
		float split = abs(texture(gate_grime,v_vertex.xz*.021).g-.5)+.5*abs(texture(gate_grime,v_vertex.xz*.093).r-.5);
		EMISSION *= mix(.035+2.*smoothstep(.085,.012,split),1.,(1.-land)*smoothstep(700.,1100.,length(from)));
		float held = 1.-smoothstep(gate_area.z,gate_area.w,length(from));
		if (held+land>0.) {
			vec3 wide = texture(gate_grime,v_vertex.xz*.011).rgb;
			vec3 mid = texture(gate_grime,v_vertex.xz*.057+.3).rgb;
			vec2 p1 = v_vertex.xz/4.;
			vec4 r = texture(gate_road,p1);
			vec4 rn = texture(gate_road_n,p1);
			vec4 e = texture(gate_soil,p1*1.07);
			vec4 en = texture(gate_soil_n,p1*1.07);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
			// Two cuts at different turns, so the repeat never lines up.
			vec2 p2 = vec2(.8*p1.x-.6*p1.y,.6*p1.x+.8*p1.y)*.83+.37;
			float swap = smoothstep(.42,.58,mid.b);
			r = mix(r,texture(gate_road,p2),swap);
			rn = mix(rn,texture(gate_road_n,p2),swap);
			e = mix(e,texture(gate_soil,p2*1.03),swap);
			en = mix(en,texture(gate_soil_n,p2*1.03),swap);
#endif
			r.rgb = real(r.rgb)*gate_wash;
			e.rgb = real(e.rgb);
			// Shoulders wander; stones of the road stand clear of the silt last.
			float side = abs(from.x+(wide.r-.5)*4.*gate_cars)-gate_half-(mid.g-.5)*(1.+2.*gate_cars);
			float soil = smoothstep(-.9,1.1,side+(e.a-r.a)*2.6+(mid.r-.5)*1.6);
			// Wheels keep two lanes clean, and press tracks into the dirt beside them.
			float across = from.x+(wide.g-.5)*1.6;
			float lane = gate_cars*smoothstep(.62,.18,abs(abs(abs(across)-3.1)-.85));
			float blown = smoothstep(.50,1.02,mid.r*.34+wide.b*.34+(.5-r.a)*.9+smoothstep(-5.,0.,side)*.42-lane*.20)*(1.-soil);
			vec3 road = mix(r.rgb*1.55,vec3(dot(r.rgb,vec3(.33)))*vec3(1.66,1.60,1.50),.35);
			soil = mix(1.,soil,held);
			vec3 burnt = mix(land_burn,gate_burn,held);
			vec3 dirt = e.rgb*vec3(.92,.90,.88)*burnt;
			float laid = 0.;
			if (land*(1.-held)>0.) {
				// The survey says where grass holds, where chalk comes through and where water ran. Its streets stay as they are.
				float open = land*(1.-held);
				vec3 blades = texture(gate_grime,vec2(v_vertex.x*.9+wide.g*3.,v_vertex.z*.23)).rgb;
				float hay = smoothstep(.22,.62,tuft*.62+(mid.g-.5)*.9+(wide.b-.5)*.7)*(1.-chalk);
				vec3 straw_ = land_straw*(.50+.55*blades.r+.35*mid.b)*mix(.82,1.12,wide.r);
				// Thicker growth and bare pans, out to where single plants no longer show.
				float stand = texture(gate_grime,v_vertex.xz*.0031+.17).g*.55+texture(gate_grime,v_vertex.xz*.0127+.61).r*.45;
				straw_ *= mix(vec3(1.10,1.04,.96),vec3(.56,.60,.50),smoothstep(.42,.66,stand));
				dirt *= mix(1.06,.74,smoothstep(.40,.70,stand));
				// From far off, clumps show as grain.
				float clump = texture(gate_grime,v_vertex.xz*.17+.3).g;
				straw_ *= mix(1.,.62+.76*clump,smoothstep(20.,90.,dist_m)*(1.-smoothstep(500.,1100.,dist_m)));
				dirt = mix(dirt,straw_,hay*open*(.62+.28*smoothstep(25.,140.,dist_m)));
				vec3 ledge_ = vec3(.43,.385,.30)*(.42+1.15*dot(stone,vec3(.4,.4,.2))+.30*mid.r);
				dirt = mix(dirt,ledge_,chalk*.78*open);
				dirt = mix(dirt,vec3(.150,.112,.074)*(.7+.6*e.a),max(wash*.75,sediment*.35)*open);
				laid = smoothstep(.006,.045,length(before_-tx_bare))*open;
			}
			vec3 c = mix(road,dirt,soil);
			if (laid>0.) {
				vec3 street = real(before_);
				street = mix(street,vec3(dot(street,vec3(.33))),.5)*1.5+vec3(.016,.014,.012);
				// Old tar with silt over it, as on the highway.
				street = mix(street,r.rgb*(1.05+.5*mid.g),.62);
				street = mix(street,vec3(.215,.170,.120)*burnt*(.7+.5*e.a),.50*smoothstep(.46,.66,mid.r*.5+wide.b*.5));
				c = mix(c,street,laid);
			}
			c = mix(c,vec3(.262,.204,.143)*burnt*(.80+.4*e.a),blown*.62);
			// Oil down the middle of each lane, tyre rubber in the wheel lines.
			float oil = gate_cars*smoothstep(.9,.1,abs(abs(across)-3.1))*smoothstep(.35,.75,mid.b)*(1.-soil);
			c *= 1.-.26*oil-.10*lane*(1.-soil);
			float track = gate_cars*smoothstep(.30,.12,abs(abs(abs(across-1.2)-12.6)-.82))*soil*smoothstep(.3,.6,wide.b);
			float lug = .5+.5*sin(v_vertex.z*42.+sign(fract(across*3.3)-.5)*1.5);
			c *= 1.-track*(.16+.10*lug);
			c *= .88+.24*wide.b;
			vec2 nm = mix((rn.rg-.5)*(1.-.7*blown),(en.rg-.5)*1.15,soil)*2.;
			float ro = mix(mix(rn.b-.10*lane,.95,blown),en.b,soil);
			ALBEDO = mix(ALBEDO,shown(c)*look_dark,max(held,land));
			ROUGHNESS = mix(ROUGHNESS,ro,max(held,land));
			SPECULAR = mix(SPECULAR,.35,max(held,land));
			normal_rough.xz = mix(normal_rough.xz,vec2(nm.x,nm.y)*1.7,max(held,land));
			normal_rough.y = 1.;
		}
	}
