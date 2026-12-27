shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://rendering/shaders/yard_fill.gdshaderinc"
uniform bool bluff = false;
uniform sampler2D pigment : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D soil_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D soil_orm : filter_linear_mipmap, repeat_enable;
uniform sampler2D plate : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D irradiance : filter_linear, repeat_disable;
uniform sampler3D volume : filter_linear, repeat_disable;
uniform vec3 tint = vec3(1.0);
uniform float scale_m = 3.2;
uniform bool baked = true;
uniform bool dynamic_probe = false;
uniform bool train = false;
uniform bool grille = false;
uniform bool apron = false;
uniform bool pit = false;
uniform bool masonry = false;
uniform bool dummy = false;
uniform bool weathered_paint = false;
uniform bool ballast = false;
uniform bool stone = false;
uniform bool steel = false;
uniform int label = 0;
uniform float bounce_gain = 3.6;
varying vec3 pos;
varying vec3 wn;

void vertex(){
	pos = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	// Align normal-map axes across radial UV islands on horizontal slabs.
	if ((apron || pit) && abs(wn.y)>.8) {
		TANGENT = vec3(1.,0.,0.);
		BINORMAL = vec3(0.,0.,1.);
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
	vec2 st = train ? UV : flat_uv / scale_m;
	vec4 texel = texture(pigment, st);
	if (grille && texel.a < .42) { discard; }
	vec3 base = texel.rgb * tint;
	vec3 data = texture(orm, st).rgb;
	vec3 bump = texture(relief, st).rgb;
	float height_noise = texture(soil_orm,flat_uv*.28).g;
	float wear = texture(soil,flat_uv*.45).r;
	if (stone || weathered_paint){
		base = tint*(.63 + .85*wear + .34*drift(flat_uv*1.4));
		data.gb = stone ? vec2(.86+.09*wear,0.) : vec2(.51+.28*wear,.26);
	}
	if (bluff) {
		float m = drift(pos.xz*.117)+.29*wear+sin(pos.x*.22+pos.z*.31)*.47;
		float h = pos.y+pos.x*.031-pos.z*.036+.42*m;
		float bands = sin(h*2.14)+.64*sin(h*5.37)+.28*sin(h*9.6);
		float line = 1.-smoothstep(.007,.064,abs(fract(h*.264)-.4));
		float shelf = .79+.27*smoothstep(-.42,.89,bands)-.17*line;
		vec3 red = mix(vec3(.162,.066,.042),vec3(.203,.139,.093),smoothstep(.32,1.,m));
		base = mix(base,red*(.65+wear*.84),.71)*shelf;
	}
	if (ballast){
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
	// Rust runoff follows vertical drainage under the truss bays.
	float streak = texture(soil,flat_uv*vec2(1.8,.075)).r;
	float rust = smoothstep(.45,.77,streak+.07*height_noise) * (1.-n.y);
	rust *= (steel || masonry) ? .55 : .12;
	base = mix(base,vec3(.22,.052,.012),rust);
	float dust = smoothstep(.39,.83,wear + .18*max(wn.y,0.) + .12*height_noise);
	dust *= .14 + .28*max(wn.y,0.);
	float grime = (1.-smoothstep(-.25,.74,pos.y+wear*.24))*(1.-n.y);
	base = mix(base,vec3(.44,.282,.13),dust*.44) * (1.-.56*grime);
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
	if (label>0 && wn.x>.8){
		vec2 uv = label==1 ? vec2((-10.-pos.z)/4.4,(4.6-pos.y)/.78) : vec2((-8.34-pos.z)/1.56,(2.78-pos.y)/1.06);
		base = mix(texture(plate,uv+.5).rgb,base,.16*rust);
		data.gb = vec2(.54+.22*wear,.28);
	}
	float rim = 0.;
	if (apron && n.y>.8) {
		float d = max(abs(pos.x),abs(pos.z));
		rim = smoothstep(53.,81.,d+14.*(drift(pos.xz*.072)-.5));
		base = mix(base,yard_fill(pos.xz,soil),rim);
		data = mix(data,vec3(1.,.88,0.),rim);
		bump = mix(bump,vec3(.5,.5,1.),rim);
	}
	ALBEDO = clamp(base,vec3(0.),vec3(1.));
	ROUGHNESS = data.g;
	METALLIC = data.b;
	AO = train ? 1. : data.r;
	NORMAL_MAP = bump;
	NORMAL_MAP_DEPTH = dummy ? .055 : (train ? .88 : .52);
	if (baked){
		vec3 probe = ((pos-vec3(-21.,.25,-32.))/vec3(3.,1.75,3.)+.5)/vec3(15.,5.,11.);
		vec3 light = dynamic_probe ? texture(volume,probe).rgb : texture(irradiance,UV2).rgb;
		EMISSION = light*base*bounce_gain*AO*(1.-.68*METALLIC)*(1.-rim);
	}
}
