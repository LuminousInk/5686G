shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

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

void fragment(){
	vec3 n = abs(wn);
	vec2 flat_uv = n.y > .7 ? pos.xz : vec2(n.x > n.z ? -pos.z : pos.x, -pos.y);
	vec2 st = train ? UV : flat_uv / scale_m;
	vec4 texel = texture(pigment, st);
	if (grille && texel.a < .42) { discard; }
	vec3 base = texel.rgb * tint;
	vec3 data = texture(orm, st).rgb;
	vec3 bump = texture(relief, st).rgb;
	vec2 ground = pos.xz * .205;
	float height_noise = texture(soil_orm,flat_uv*.28).g;
	float wear = texture(soil,flat_uv*.45).r;
	if (apron && n.y>.7){
		float edge = max(abs(pos.x)-14.,abs(pos.z)-10.7);
		float blend = smoothstep(-.6,.65,edge+2.0*(wear-.49));
		base = mix(base,texture(soil,ground).rgb,blend);
		data = mix(data,texture(soil_orm,ground).rgb,blend);
		bump = mix(bump,texture(soil_normal,ground).rgb,blend);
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
		stripe += (1.-smoothstep(.055,.07,abs(abs(pos.z)-1.85)))*step(8.4,pos.x)*step(pos.x,14.1);
		float chip = smoothstep(.25,.55,wear+height_noise*.16);
		base = mix(base,vec3(.93,.49,.032),stripe*chip);
		if (pit){
			float drips = smoothstep(.52,.78,texture(soil,pos.xz*vec2(.38,1.3)).r);
			base *= .46-.33*drips;
			data.gb = vec2(.23-.14*drips,.27+.15*drips);
		}
	}
	if (label>0 && wn.x>.8){
		vec2 uv = label==1 ? vec2(-pos.z/4.4,(4.6-pos.y)/.78) : vec2((1.66-pos.z)/1.56,(2.78-pos.y)/1.06);
		base = mix(texture(plate,uv+.5).rgb,base,.16*rust);
		data.gb = vec2(.54+.22*wear,.28);
	}
	ALBEDO = clamp(base,vec3(0.),vec3(1.));
	ROUGHNESS = data.g;
	METALLIC = data.b;
	AO = train ? 1. : data.r;
	NORMAL_MAP = bump;
	NORMAL_MAP_DEPTH = dummy ? .055 : (train ? .88 : .52);
	if (baked){
		vec3 probe = ((pos-vec3(-14.,.25,-10.))/vec3(2.,1.75,2.)+.5)/vec3(15.,5.,11.);
		vec3 light = dynamic_probe ? texture(volume,probe).rgb : texture(irradiance,UV2).rgb;
		EMISSION = light*base*bounce_gain*AO*(1.-.68*METALLIC);
	}
}
