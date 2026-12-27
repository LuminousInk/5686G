shader_type spatial;
uniform sampler2D ripples : repeat_enable, filter_linear_mipmap;
varying vec2 flow;
void vertex() {
	flow = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
}
void fragment() {
	vec2 ripple = texture(ripples,flow*vec2(.34,.67)+TIME*vec2(.012,.028)).rg;
	ripple += texture(ripples,flow.yx*.24+TIME*vec2(.014,-.007)).gr;
	ripple -= 1.;
	float bank = smoothstep(.32,.5,abs(UV.x-.5)+.1*ripple.x);
	ALBEDO = mix(vec3(.024,.06,.049),vec3(.123,.097,.045),bank);
	NORMAL_MAP = vec3(.5+ripple*.24,1.);
	ROUGHNESS = .145+.21*bank;
	SPECULAR = .32;
}
