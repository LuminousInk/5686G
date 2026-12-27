shader_type spatial;
render_mode cull_disabled;

uniform sampler2D corrosion : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wear : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scars : hint_normal, filter_linear_mipmap, repeat_enable;
varying vec3 at;
varying vec3 axis;

void vertex(){
	at = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	axis = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment(){
	vec3 w = pow(abs(axis),vec3(6.));
	w /= dot(w,vec3(1.));
	vec3 p = at * vec3(.36,.25,.36);
	vec2 u = (w.x>w.z ? p.zy : p.xy);
	if (w.y>.5) u = p.xz;
	vec3 oxide = texture(corrosion,u).rgb;
	vec3 grain = texture(wear,u*1.28).rgb;
	vec3 pit = texture(wear,u*4.65).rgb;
	vec3 run = texture(wear,u*vec2(2.6,.38)).rgb;
	float raw = grain.b*.49+pit.r*.23+run.g*.36+oxide.g*.27;
	float paint = smoothstep(.50,.59,raw);
	float dark = 1.-smoothstep(.042,.36,abs(grain.g-.54));
	float rust = clamp(1.-paint*.96+.16*dark,0.,1.);
	vec3 base = pow(COLOR.rgb,vec3(2.18));
	vec3 iron = mix(vec3(.071,.022,.011),vec3(.235,.063,.022),clamp(oxide.r*2.8+run.b*.32,0.,1.));
	float k = COLOR.a;
	vec3 chipped = mix(base,iron,rust*k);
	chipped *= (.41+.6*grain.b+.28*pit.g+.17*run.g);
	ALBEDO = chipped*.76;
	METALLIC = k*(.41-.24*rust);
	ROUGHNESS = mix(.57,.918,rust)+.074*pit.r;
	vec2 mark = texture(scars,u).rg-.5;
	vec3 d = w.x*vec3(0.,mark.y,mark.x)+w.y*vec3(mark.x,0.,mark.y)+w.z*vec3(mark,0.);
	NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*d*(.31+.64*rust));
}
