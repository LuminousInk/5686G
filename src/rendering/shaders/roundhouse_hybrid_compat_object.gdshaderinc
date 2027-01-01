// Compatibility object material: original surface formula, compile-time role specialization.
// No terrain samplers; original photographed color, relief, ORM and baked lighting retained.
uniform sampler2D pigment : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil : source_color, filter_linear_mipmap, repeat_enable;
#ifdef LS_SOIL_NORMAL
uniform sampler2D soil_normal : hint_normal, filter_linear_mipmap, repeat_enable;
#endif
#ifdef LS_DIRECT_MOBILE
#define soil_orm orm
#else
uniform sampler2D soil_orm : filter_linear_mipmap, repeat_enable;
#endif
#ifdef LS_PLATE
uniform sampler2D plate : source_color, filter_linear_mipmap, repeat_disable;
#endif
#ifdef LS_DYNAMIC_PROBE
uniform sampler3D volume : filter_linear, repeat_disable;
#else
uniform sampler2D irradiance : filter_linear, repeat_disable;
#endif
uniform vec3 tint = vec3(1.0);
uniform float scale_m = 3.2;
uniform bool baked = true;
uniform bool train = false;
uniform bool grille = false;
uniform bool apron = false;
uniform bool pit = false;
uniform bool masonry = false;
uniform bool dummy = false;
uniform bool weathered_paint = false;
uniform bool roof_weathered = false;
uniform bool ballast = false;
uniform bool stone = false;
uniform bool steel = false;
uniform int label = 0;
uniform float bounce_gain = 3.6;
// The atlases hold sunlight bounced off red sand and nothing from the sky, so their colour is read at part strength.
uniform float bounce_color = 0.62;
uniform bool scanned = false;
uniform bool sleeper = false;
uniform bool rail = false;
varying vec3 pos;
varying vec3 wn;

void vertex(){
	pos = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	// Align normal-map axes across radial UV islands on horizontal slabs.
	if ((apron || pit) && abs(wn.y)>.8) {
		TANGENT = vec3(1.,0.,0.);
		BINORMAL = vec3(0.,0.,scanned ? -1. : 1.);
	}
}

float hash2(vec2 v){
	vec3 a = fract(v.xyx*vec3(.1031,.1030,.0973));
	a += dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}

float drift(vec2 v){
	vec2 q = floor(v);
	vec2 u = smoothstep(vec2(0.),vec2(1.),fract(v));
	return mix(mix(hash2(q),hash2(q+vec2(1,0)),u.x),
		mix(hash2(q+vec2(0,1)),hash2(q+1.),u.x),u.y);
}

void fragment(){
	vec3 n = abs(wn);
	vec2 flat_uv = n.y > .7 ? pos.xz : vec2(n.x > n.z ? -pos.z : pos.x, -pos.y);
	vec2 st = train ? UV : (scanned && (sleeper || rail) ? UV/scale_m : flat_uv / scale_m);
	vec4 texel = texture(pigment, st);
	if (grille && texel.a < .42) { discard; }
	vec3 base = texel.rgb * tint;
	vec3 material_data = texture(orm, st).rgb;
	vec3 data = material_data;
	vec3 bump = texture(relief, st).rgb;
	float height_noise = texture(soil_orm,flat_uv*.28).g;
	float wear = texture(soil,flat_uv*.45).r;
	if (stone || weathered_paint){
		base = tint*(.63 + .85*wear + .34*drift(flat_uv*1.4));
		data.gb = stone ? vec2(.86+.09*wear,0.) : vec2(.51+.28*wear,.26);
		if (scanned && weathered_paint){
			// Sun-chalked paint, worn through to the scanned rust underneath.
			float worn = smoothstep(.52,.68,drift(flat_uv*.9+3.)*.42+drift(flat_uv*5.3)*.26+texel.a*.34);
			vec3 chalk = mix(vec3(dot(tint,vec3(.3,.6,.1))),tint,.72)*(.72+.42*drift(flat_uv*.55+8.))+.018;
			base = mix(chalk,texel.rgb,worn*.85);
			data.gb = vec2(mix(.62,.86,worn),0.);
		}
	}
	// Exposed original iron sheet and rust maps, with a little surviving
	// painted roof pigment. This affects only the exact opted-in roof surface.
	if (roof_weathered && weathered_paint){
		float luma = dot(tint,vec3(.2126,.7152,.0722));
		vec3 aged_paint = mix(tint,vec3(luma),.22)*(.72+.30*wear);
		float iron_luma = dot(texel.rgb,vec3(.2126,.7152,.0722));
		float exposed = 1.-smoothstep(.065,.24,iron_luma);
		base = mix(aged_paint,texel.rgb,.72+.16*exposed);
		data = mix(data,material_data,.75);
	}
#ifdef LS_SOIL_NORMAL
	if (ballast && !scanned){
		float gravel = drift(pos.xz*16.);
		base *= .48 + 1.42*gravel;
		bump = texture(soil_normal,pos.xz*1.8).rgb;
	}
	if (apron && n.y>.7){
		// Broken caliche shelves transition into iron-rich sand and fine dust.
		vec2 warp = vec2(drift(pos.xz*.24),drift(pos.xz*.21+61.));
		vec2 ground = pos.xz*.205 + .39*warp;
		vec2 secondary = mat2(vec2(.8,.6),vec2(-.6,.8))*pos.xz*.324 - .25*warp;
		float wind = drift(pos.xz*vec2(.051,.083)+31.)*.53
			+ warp.x*.25 + drift(pos.xz*1.8)*.12 + .12*wear;
		float crust = smoothstep(.36,.63,wind);
		float detail = 1.-smoothstep(7.,39.,distance(CAMERA_POSITION_WORLD,pos));
		vec3 sand = mix(texture(soil,ground).rgb,texture(soil,secondary).rgb,.22+.53*warp.y);
		vec3 clay = mix(vec3(.31,.239,.157),base,detail*.58);
		vec3 minerals = mix(sand*vec3(.56,.55,.60),clay*vec3(1.28,1.27,1.18),crust);
		base = minerals*(.54+.59*drift(pos.xz*.128)+.22*height_noise+.18*warp.y);
		data = mix(texture(soil_orm,ground).rgb,data,crust*detail*.62);
		bump = mix(texture(soil_normal,ground).rgb,bump,crust*detail);
	}
#endif
#ifdef LS_DIRECT_MOBILE
	// The handset retains the original photographed apron and ballast maps,
	// but samples the role directly rather than the full multi-map blend.
	if (scanned && (apron || ballast) && n.y>.7) {
		base = texel.rgb * (0.85 + 0.25*wear);
		data = vec3(material_data.r, max(material_data.g,0.85),0.);
		bump = texture(relief,st).rgb;
	}
#endif
	// Rust runoff follows vertical drainage under the truss bays.
	float streak = texture(soil,flat_uv*vec2(1.8,.075)).r;
	float rust = smoothstep(.45,.77,streak+.07*height_noise) * (1.-n.y);
	rust *= (steel || masonry) ? .55 : .12;
	#ifdef LS_DIRECT_MOBILE
	bool earth = scanned && (apron || ballast) && n.y>.7;
#else
	bool earth = false; // Scanned desktop terrain has its own shader role.
#endif
	if (scanned){
		// Scanned iron and brick already carry their own rust; only the streaks are added.
		rust *= earth ? 0. : .5;
	}
	base = mix(base,scanned ? vec3(.105,.052,.028) : vec3(.22,.052,.012),rust);
	if (scanned && masonry){
		// Forty years of engines under these lintels.
		float soot = smoothstep(3.6,6.0,pos.y+1.4*drift(flat_uv*vec2(.7,.25)))*(.55+.45*drift(flat_uv*vec2(2.6,.5)));
		base *= 1.-.62*soot;
	}
	float dust = smoothstep(.39,.83,wear + .18*max(wn.y,0.) + .12*height_noise);
	dust *= .14 + .28*max(wn.y,0.);
	float grime = (1.-smoothstep(-.25,.74,pos.y+wear*.24))*(1.-n.y);
	if (earth) { dust = 0.; }
	base = mix(base,scanned ? vec3(.36,.285,.19) : vec3(.44,.282,.13),dust*.44) * (1.-(scanned ? .34 : .56)*grime);
	if (scanned && sleeper){
		// Weathered grey ties, split ends, tar in the shade of the rail.
		float tie = hash2(floor(pos.xz*1.7));
		base *= .52+.52*tie;
		base = mix(base,vec3(.30,.235,.155),smoothstep(.45,.75,drift(pos.xz*2.3)+.25*wear)*.55*max(wn.y,0.));
	}
	if (scanned && rail){
		// Rusted web, with a dull line along the crown where wheels still run.
		float face = (pos.y-.067)/.088;
		// The baked rail is a plain bar: shade its waist so it reads as head, web and foot.
		base *= mix(1.,.30,(1.-smoothstep(.2,.5,n.y))*smoothstep(.12,.28,face)*(1.-smoothstep(.58,.72,face)));
		float crown = smoothstep(.75,.95,wn.y)*smoothstep(.10,.13,pos.y);
		base = mix(base,vec3(.30,.27,.235),crown*.65);
		data = mix(data,vec3(1.,.42,.75),crown*.65);
	}
	data.g = clamp(data.g+.14*dust+.12*rust,.085,.96);
	data.b *= (1.-dust)*(1.-rust);
	if (dummy){
		base = tint*(.94+.08*wear);
		data = vec3(.97,.63+.12*wear,.02);
	}
	// World-space top projection on the concrete ring and the wet turntable.
	if ((apron || pit) && n.y>.8){
		float r = length(pos.xz);
		float stripe = 1.-smoothstep(.074,.092,abs(r-8.29));
		float chip = smoothstep(.25,.55,wear+height_noise*.16);
		base = mix(base,vec3(.93,.49,.032),stripe*chip);
		if (pit){
			float drips = smoothstep(.52,.78,texture(soil,pos.xz*vec2(.38,1.3)).r);
			base *= .46-.33*drips;
			data.gb = vec2(.23-.14*drips,.27+.15*drips);
		}
	}
#ifdef LS_PLATE
	if (label>0 && wn.x>.8){
		vec2 uv = label==1 ? vec2((-10.-pos.z)/4.4,(4.6-pos.y)/.78) : vec2((-8.34-pos.z)/1.56,(2.78-pos.y)/1.06);
		base = mix(texture(plate,uv+.5).rgb,base,.16*rust);
		data.gb = vec2(.54+.22*wear,.28);
	}
#endif
	ALBEDO = clamp(base,vec3(0.),vec3(1.));
	ROUGHNESS = data.g;
	METALLIC = data.b;
	// Dry timber and dirt keep no shine, however low the sun.
	if (scanned && (sleeper || earth)) {
		SPECULAR = .12;
	}
	AO = train ? 1. : data.r;
	NORMAL_MAP = bump;
	NORMAL_MAP_DEPTH = dummy ? .055 : (train ? .88 : (scanned ? .95 : .52));
	if (baked){
#ifdef LS_DYNAMIC_PROBE
		vec3 probe = ((pos-vec3(-21.,.25,-32.))/vec3(3.,1.75,3.)+.5)/vec3(15.,5.,11.);
		vec3 light = texture(volume,probe).rgb;
#else
		vec3 light = texture(irradiance,UV2).rgb;
#endif
		light = mix(vec3(dot(light,vec3(.2126,.7152,.0722))),light,bounce_color);
		// Open ground already has the whole sky; baked light on top of it bleached the sand white.
		if (earth) { light /= 1.+9.*dot(light,vec3(.2126,.7152,.0722)); }
		EMISSION = light*base*bounce_gain*AO*(1.-.68*METALLIC);
	}
}
