shader_type spatial;
uniform sampler2D iron : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D orm : repeat_enable, filter_linear_mipmap;
varying vec2 plane;
varying vec3 local;
void vertex() {
	local = VERTEX;
	vec3 n = abs(NORMAL);
	plane = n.z > .6 ? local.xy : (n.x > .6 ? local.zy : local.xz);
}
void fragment() {
	vec2 uv = plane * vec2(.51,.37);
	vec3 base = pow(COLOR.rgb,vec3(2.2));
	vec3 dust = texture(iron,uv).rgb;
	vec3 mask = texture(orm,uv).rgb;
	float patina = texture(iron,uv*vec2(1.75,.41)+vec2(.24,.5)).r;
	float rust = smoothstep(.19,.32,patina+.08*dust.r);
	vec3 paint = base * (.50+2.6*dust.r);
	ALBEDO = mix(paint,vec3(.41,.105,.022)*(.45+dust.r),rust*.81);
	METALLIC = .34+.24*mask.b;
	ROUGHNESS = clamp(.39+mask.g*.52+rust*.15,.38,.96);
	AO = mask.r;
	if(COLOR.a<.5) { EMISSION = vec3(5.6,2.1,.42); }
}
