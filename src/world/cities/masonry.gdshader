shader_type spatial;
uniform sampler2D concrete : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bricks : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2DArray facade_scan : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray facade_bump : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool use_scans = false;
varying vec3 pos;
varying vec3 eye_local;
varying flat vec3 span;
varying vec3 local;
varying vec3 normal;
varying flat float seed;

float hash21(vec2 p) {
	vec3 v = fract(p.xyx*vec3(.103,.110,.123));
	v += dot(v,v.zxy+31.4);
	return fract((v.x+v.z)*v.y);
}
void vertex() {
	vec3 shape = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	// Keep coursing aligned to each rotated facade and to its roofline.
	local = (VERTEX-vec3(0.,.5,0.))*shape;
	pos = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	normal = NORMAL;
	span=shape;
	eye_local=(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz*shape-VERTEX*shape;
	seed = hash21(floor(MODEL_MATRIX[3].xz));
}
void fragment() {
	vec2 wall = vec2(abs(normal.x)>.5 ? local.z : local.x, local.y);
	vec2 uv = abs(normal.y)>.5 ? pos.xz : wall;
	vec3 grain = texture(concrete,uv*.21).rgb;
	float soot = texture(concrete,uv*.042+seed).g;
	vec3 tint = COLOR.rgb*(.46+grain*1.4+soot);
	float distance_fade=1.-smoothstep(51.,242.,length(VERTEX));
	float vertical=1.-step(.5,abs(normal.y));
	float lintel=step(.73,COLOR.a)*vertical;
	vec2 ray_uv=vec2(abs(normal.x)>.5 ? eye_local.z : eye_local.x,eye_local.y)/max(1.5,abs(dot(eye_local,normal)));
	vec3 irregular=texture(stone_n,uv*.22).rgb;
	float rough=.73+grain.b*.23;
	float mat_ao=1.;
	vec2 surface_d=vec2(abs(normal.x)>.5 ? span.z : span.x,span.y);
	if (use_scans && distance_fade>.0) {
		// Bond width and lift height are measured in metres. Joint spacing
		// stays consistent when the same wall is used on a larger building.
		float layer=seed<.19?7.:(seed<.38?0.:(seed<.59?3.:(seed<.77?4.:2.)));
		if(lintel<.5) layer=(vertical>.5 && min(span.x,span.z)<.49)?6.:5.;
		if(COLOR.a>.49 && COLOR.a<.54) layer=1.;
		float scale=layer==7.?.48:(layer==5.?.32:(layer==4.?.265:(layer==2.?.49:.405)));
		vec2 masonry_uv=uv*scale+vec2(seed,seed*7.);
		vec4 plaster=texture(facade_scan,vec3(masonry_uv,layer));
		vec4 foundation=texture(facade_scan,vec3(uv*.39+seed,1.));
		vec4 damage=texture(facade_scan,vec3(uv*.066+vec2(seed,.15),3.));
		vec4 stucco=texture(facade_bump,vec3(masonry_uv,layer));
		vec4 spall=texture(facade_bump,vec3(uv*.39+seed,1.));
		// Two scans have a non-neutral mean in their supplied normal channels.
		if(layer==7.) stucco.xy+=vec2(.08,.073);
		if(layer==1.) stucco.xy-=vec2(.214,.218);
		spall.xy-=vec2(.214,.218);
		float heel=1.-smoothstep(.1,2.5,max(local.y+span.y,0.));
		float crown=1.-smoothstep(.0,.88,abs(local.y));
		float raw_edge=1.-smoothstep(.06,.55,surface_d.x*.5-abs(uv.x));
		float pitting=clamp(.54+damage.g*.69-plaster.a*.29+foundation.a*.19-soot*.54,.0,1.);
		float chip=smoothstep(.61,.755,pitting+raw_edge*.21+heel*.16+crown*.08)*vertical;
		if(layer==6.) chip=0.;
		vec3 substrate=mix(plaster.rgb,foundation.rgb,chip*.89);
		vec3 deposit=mix(vec3(.91,.93,.9),vec3(1.04,.94,.84),seed);
		deposit*=.72+damage.r*.71;
		float scour=1.-.37*heel-.28*crown-.15*raw_edge;
		vec3 scan=substrate*(vec3(.43)+COLOR.rgb*.94)*deposit*scour;
		if(layer==2.) scan*=.75;
		if(layer==6.) scan=mix(scan,COLOR.rgb*(.24+plaster.r*1.85),.46);
		if(layer==5. && vertical<.5) scan*=1.15;
		tint=mix(tint,scan,distance_fade*.90);
		irregular=mix(irregular,mix(stucco.rgb,spall.rgb,chip),distance_fade*.94);
		mat_ao=mix(1.,clamp(.67+plaster.a*.52-.12*heel,.51,1.),distance_fade);
		rough=mix(rough,clamp(stucco.a+.06*damage.r,.57,.985),distance_fade);
	}
	float hot = float(abs(COLOR.a-.83)<.05 || COLOR.a<.45);
	float glass = 0.;
	float lit = 0.;
	if (abs(normal.y)<.3 && COLOR.a>.74) {
		// Vary the bay width, sill and framing by building rather than
		// repeating the same square opening at every address.
		bool curtain = seed>.78;
		bool mill = seed<.18;
		bool tenement = seed>.42 && seed<.57;
		float bay = curtain ? 1.64 : (mill ? 4.25 : (tenement ? 2.11 : 3.4));
		vec2 layout = wall/vec2(bay,3.5)+vec2(.5,0.);
		vec2 pane = fract(layout);
		vec2 edge = abs(pane-.5);
		float state = hash21(floor(layout)+seed);
		float shell = smoothstep(.18,.31,soot+.08*grain.r);
		if(seed<.38 && !use_scans){
			tint *= .42+2.6*texture(bricks,wall*vec2(.28,.34)).rgb;
		}
		// Soot accumulates under sills. Some floors have lost every other pane.
		vec2 frame = vec2(.339,.31);
		if (mill) {
			frame = vec2(.437,.203);
			tint *= vec3(.73,.61,.57);
		} else if (curtain) {
			frame = vec2(.481,.426);
			tint = mix(tint,vec3(.053,.081,.073),.76);
		} else if (tenement) {
			frame = vec2(.273,.354);
			tint *= vec3(.84,.71,.61);
		}
		float opening = max(edge.x-frame.x,edge.y-frame.y);
		float recess = 1.-smoothstep(.01,.045,opening);
		float muntin = min(edge.x,abs(pane.y-.63));
		if (mill) muntin = min(abs(fract(layout.x*4.)-.5)*.25,abs(pane.y-.46));
		if (curtain) muntin = abs(pane.y-.24);
		glass = (1.-smoothstep(-.035,-.017,opening))*smoothstep(.007,.023,muntin);
		glass *= step(.11,state);
		vec3 pane_tint = mix(vec3(.007,.009,.009),vec3(.046,.076,.084),step(.42,state));
		float drip = texture(concrete,wall*vec2(.7,.05)).g;
		tint *= (.52+.44*shell+.25*drip)*(.72+.28*smoothstep(.0,.08,pane.y));
		tint *= 1.-.62*recess;
		tint += vec3(.07,.05,.04)*step(.935,pane.y);
		if (curtain) {
			float reflection = smoothstep(.21,.89,hash21(floor(layout*vec2(.33,.2))+seed));
			pane_tint += vec3(.035,.061,.074)*reflection;
		}
		// A shallow reveal and an inset wall remain visible through broken glass.
		// The displacement follows the view direction from either street.
		vec2 back=abs(pane-.5-ray_uv*vec2(.27/bay,.084));
		float ledge=max(back.x-frame.x,back.y-frame.y);
		float reveal=smoothstep(-.026,.012,ledge)*recess;
		vec2 inner=floor(layout+vec2(.0,.001));
		vec2 reflection_uv=wall*.17-ray_uv*.62;
		float reflected=texture(concrete,reflection_uv*.19+vec2(seed,.47)).r;
		float missing=step(.57,hash21(inner*1.1+seed*37.));
		float splinter=texture(concrete,wall*.84).r;
		float fracture=smoothstep(.17,.43,splinter+edge.y*.31-missing*.16);
		float grime=texture(concrete,wall*vec2(.66,.042)).g;
		float shards=mix(1.,fracture,missing);
		vec3 lining=mix(vec3(.011,.009,.008),vec3(.046,.031,.019),step(.24,pane.y));
		lining*=.62+.65*reflected;
		vec3 dirty=pane_tint*(.59+.83*reflected)+grain*.018;
		vec3 interior=mix(lining,dirty,shards);
		interior=mix(interior,vec3(.079,.059,.046)*(.48+grime),reveal*.87*distance_fade);
		tint=mix(tint,interior,glass);
		glass*=shards*(1.-.87*reveal);
		float scorch = smoothstep(.17,.34,soot+.13*drip);
		tint *= mix(.51,1.08,scorch);
		lit = glass*step(.966,state)*(.6+drip);
	}
	// Contamination gathers at leaking sills and in porous masonry.
	// Retaining walls and stair plinths remain dull, non-emissive stone.
	float fallout = hot*smoothstep(.18,.55,grain.g+.57*soot);
	float staining = fallout*(.19+.78*lintel);
	ALBEDO = tint*mix(vec3(.69),vec3(.38,.49,.31),staining);
	EMISSION = staining*lintel*vec3(.003,.012,.001)*(.22+grain.g+soot);
	EMISSION += mix(vec3(.85,.33,.076),vec3(.19,.93,.063),hot)*lit;
	if(COLOR.a<.2) EMISSION = COLOR.rgb*2.8;
	AO=mat_ao;
	NORMAL_MAP = clamp(irregular,vec3(.01),vec3(1.));
	NORMAL_MAP_DEPTH = .7*(1.-glass);
	ROUGHNESS = mix(rough,.31,glass);
}
