shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

// The response map uses raw linear channels. Keep the original color UVs.
uniform sampler2D enamel : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D response : filter_linear_mipmap, repeat_disable;
uniform vec4 base : source_color = vec4(1.0);
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 burst : source_color = vec4(1.0);
uniform float metal : hint_range(0, 1) = 0.5;
uniform float finish_roughness : hint_range(0, 1) = 0.5;
uniform float power : hint_range(0, 1) = 0.0;
uniform float pulse : hint_range(0, 1) = 0.0;

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 color = texture(enamel, UV).rgb * base.rgb;
	vec4 map = texture(response, UV);
	float cut = max(0.0, (map.r - 0.5) * 2.0);
	float stain = max(0.0, (0.5 - map.r) * 2.0);
	float mark = max(0.0, (0.5 - map.g) * 2.0);
	float rust = max(0.0, (map.g - 0.5) * 2.0);
	float bright = smoothstep(0.1, 1.0, cut);
	vec3 brush = mix(color, vec3(0.138, 0.043, 0.013), rust * 0.96);
	brush = mix(brush, vec3(0.92, 0.332, 0.048), mark);
	brush = mix(brush, vec3(0.58, 0.55, 0.50), bright);
	ALBEDO = brush * (0.42 + 0.58 * map.b) * (1.0 - 0.86 * stain);
	METALLIC = clamp(metal * (1.0 - 0.54 * rust - 0.65 * mark) + bright * 0.45, 0.0, 0.98);
	ROUGHNESS = clamp(finish_roughness + 0.30 * rust + 0.22 * stain - 0.19 * bright, 0.31, 0.96);
	AO = map.b;
	AO_LIGHT_AFFECT = 0.5;
	vec3 current = mix(tint.rgb, vec3(1.0, 0.96, 0.72), 0.54 * smoothstep(0.70, 1.0, power));
	vec3 flash = mix(burst.rgb, vec3(1.0, 0.9, 0.55), 0.14);
	EMISSION = map.a * (current * (0.015 + 2.5 * power * power) + flash * 4.8 * pulse);
}
