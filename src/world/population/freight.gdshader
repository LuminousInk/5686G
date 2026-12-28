shader_type spatial;

// Weathering is fixed in the metal's frame of reference. The original
// vertex paint identifies each service. Rubber retains its darker tread.
uniform sampler2D scars : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D flats : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D oxide : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform bool tire = false;
varying vec3 local;
varying vec3 axis;

void vertex() {
	local = VERTEX;
	axis = NORMAL;
}

void fragment() {
	vec3 w = pow(abs(axis),vec3(6.));
	w /= max(dot(w,vec3(1.)),.0001);
	vec2 uv = w.x>w.z ? local.zy : local.xy;
	if (w.y>.5) uv = local.xz;
	uv *= vec2(.422,.357);
	vec3 iron = texture(oxide,uv).rgb;
	vec3 scale = texture(grit,uv*1.473).rgb;
	vec3 speckle = texture(grit,uv*5.817).rgb;
	float scratch = smoothstep(.38,.75,scale.r*speckle.g+scale.g*.512);
	vec3 base = pow(max(COLOR.rgb,vec3(.0)),vec3(1.21));
	bool rubber = tire && max(base.r,max(base.b,base.g))<.104;
	vec3 rust = mix(vec3(.064,.018,.007),vec3(.217,.061,.019),clamp(iron.r*2.964,0.,1.));
	float chip = (rubber ? .0 : .335)*scratch;
	float mud = tire ? .191 : mix(.223,.028,smoothstep(.24,2.736,local.y));
	mud += .114*max(axis.y,0.);
	vec3 soil = texture(scars,uv*.887).rgb;
	vec3 paint = mix(base,rust,chip)*(.714+.374*scale.g+.236*speckle.r);
	ALBEDO = mix(paint,soil*vec3(.74,.68,.59),mud*(.11+1.176*scale.r));
	METALLIC = rubber ? .0 : .349*(1.-chip);
	ROUGHNESS = clamp(.493+mud*.48+chip*.286+speckle.r*.157,.46,.966);
	vec2 bump = texture(flats,uv).rg-.5;
	vec3 d = w.x*vec3(0.,bump.y,bump.x)+w.y*vec3(bump.x,0.,bump.y)+w.z*vec3(bump,0.);
	NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*d*(.35+.42*scratch));
}
