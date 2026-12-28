shader_type spatial;
render_mode cull_disabled;

// The rail head, web and ballast share geometry. The sign of the second
// coordinate separates iron from the stone shoulder on both running lines.
uniform sampler2D scree : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D crushed_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D loam : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec2 q = vec2(place.x + .317*place.z, place.z - .317*place.x) + place.y*vec2(.18,.26);
	vec4 gravel = texture(scree,q*.296);
	vec4 sand = texture(loam,q*.217);
	vec4 scale = texture(scree,vec2(q.y,-q.x)*.143+vec2(.37,.19));
	float salt = mix(sand.a,scale.a,.42);
	float shade = .671+.339*sand.r+.413*salt;
	float body = smoothstep(.191,.774,gravel.a*.794+.387*salt);
	vec3 rock = gravel.rgb*vec3(.644,.581,.576)+vec3(.019,.014,.012);
	vec3 dirt = sand.rgb*vec3(.729,.622,.528)+vec3(.028,.021,.016);
	float shoulder = smoothstep(.167,.994,UV.y+.54*(salt-.53)+.22*(gravel.a-.46));
	vec3 color = mix(rock,dirt,shoulder*.643+.318*(1.-body))*shade;
	color *= .75+.461*gravel.a+.171*scale.r;
	vec2 chip = texture(crushed_n,q*.296).rg*2.-1.;
	float rough = .826+.144*(1.-gravel.a);
	float metal = .0;
	float ao = .613+.356*gravel.a;
	if (UV.y < -.1){
		// Polished running strip over a rusted web.
		float patina = smoothstep(.273,.631,salt*.613+gravel.a*.52);
		float glint = smoothstep(1.4,1.56,-UV.y);
		vec3 oxide = mix(vec3(.127,.074,.031),vec3(.263,.108,.052),patina);
		color = mix(oxide,vec3(.296,.222,.168),glint*(.579+.354*patina));
		metal = .368+.471*glint;
		rough = .769-.416*glint+.127*gravel.a;
		ao = .72+.26*glint;
	} else {
		// The outer portion merges into loose soil in shallow scallops.
		float rim = .407+.232*salt+.42*(gravel.a-.5)+.21*(sand.a-.6);
		if (UV.y<1.5 && UV.y>rim) discard;
		vec3 ground = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
		if (ground.y<0.) ground = -ground;
		vec3 chisel = vec3(chip.x,0.,chip.y);
		NORMAL = normalize(mat3(VIEW_MATRIX)*(ground+chisel*(.71-.27*shoulder)));
		color *= 1.+.31*shoulder+.093*salt;
	}
	ALBEDO = color;
	METALLIC = metal;
	ROUGHNESS = rough;
	AO = ao;
}
