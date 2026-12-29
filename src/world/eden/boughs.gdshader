shader_type spatial;

// On the first reduction retain the source bark wherever a whole face
// belongs to one UV island. A collapsed edge must never span the atlas.
uniform sampler2D pigment : source_color, filter_linear_mipmap;
void fragment() {
	vec3 sampled = pow(COLOR.rgb,vec3(2.2));
	ALBEDO = mix(sampled,texture(pigment,UV).rgb,COLOR.a);
	ROUGHNESS = .91;
}
