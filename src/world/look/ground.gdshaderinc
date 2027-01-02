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
		vec3 dead = real(ALBEDO);
		dead = mix(dead,vec3(dot(dead,vec3(.3,.5,.2)))*vec3(1.30,1.,.68),.88);
		ALBEDO = mix(ALBEDO,shown(dead),1.-smoothstep(700.,1100.,length(from)));
		// Where the ground glows, it does so through its cracks, not as a lit lawn.
		float split = abs(texture(gate_grime,v_vertex.xz*.021).g-.5)+.5*abs(texture(gate_grime,v_vertex.xz*.093).r-.5);
		EMISSION *= mix(.035+2.*smoothstep(.085,.012,split),1.,smoothstep(700.,1100.,length(from)));
		float held = 1.-smoothstep(gate_area.z,gate_area.w,length(from));
		if (held>0.) {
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
			vec3 dirt = e.rgb*vec3(.92,.90,.88)*gate_burn;
			vec3 c = mix(road,dirt,soil);
			c = mix(c,vec3(.262,.204,.143)*gate_burn*(.80+.4*e.a),blown*.62);
			// Oil down the middle of each lane, tyre rubber in the wheel lines.
			float oil = gate_cars*smoothstep(.9,.1,abs(abs(across)-3.1))*smoothstep(.35,.75,mid.b)*(1.-soil);
			c *= 1.-.26*oil-.10*lane*(1.-soil);
			float track = gate_cars*smoothstep(.30,.12,abs(abs(abs(across-1.2)-12.6)-.82))*soil*smoothstep(.3,.6,wide.b);
			float lug = .5+.5*sin(v_vertex.z*42.+sign(fract(across*3.3)-.5)*1.5);
			c *= 1.-track*(.16+.10*lug);
			c *= .88+.24*wide.b;
			vec2 nm = mix((rn.rg-.5)*(1.-.7*blown),(en.rg-.5)*1.15,soil)*2.;
			float ro = mix(mix(rn.b-.10*lane,.95,blown),en.b,soil);
			ALBEDO = mix(ALBEDO,shown(c),held);
			ROUGHNESS = mix(ROUGHNESS,ro,held);
			SPECULAR = mix(SPECULAR,.35,held);
			normal_rough.xz = mix(normal_rough.xz,vec2(nm.x,nm.y)*1.7,held);
			normal_rough.y = 1.;
		}
	}
