shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D cloth : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D stitch : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 pigment : source_color = vec3(0.4,0.48,0.55);


void fragment() {
	vec3 texel = texture(cloth, UV).rgb;
	float dye = smoothstep(0.003, 0.028, texel.g - max(texel.r, texel.b));
	float weave = 0.986 + 0.014 * sin(3600.0 * UV.y) * sin(4000.0 * UV.x);
	vec3 dyed = clamp(texel.g * 4.2, 0.26, 1.55) * pigment;
	ALBEDO = mix(texel * 0.98, dyed, dye) * weave;
	NORMAL_MAP = texture(stitch, UV).rgb;
	NORMAL_MAP_DEPTH = 0.62;
	ROUGHNESS = mix(0.62, 0.91, dye);
	SPECULAR = 0.23;
}
