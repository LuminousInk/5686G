shader_type spatial;
render_mode depth_draw_never, diffuse_burley, specular_schlick_ggx;

// RG tangent-space normal, B exposed grain, A coverage. The plate runs in
// linear space. Columns vary shape, rows select the actual struck material.
uniform sampler2D fracture : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float elapsed = 0.;
varying flat vec4 print_data;
varying flat vec4 matter;

void vertex() {
	print_data=INSTANCE_CUSTOM;
	matter=COLOR;
}

void fragment() {
	float kind=print_data.x;
	vec2 tile=(UV+vec2(print_data.y,kind))/vec2(3.,4.);
	vec4 texel=texture(fracture,tile);
	if (texel.a<.021) {discard;}
	float fresh=texel.b;
	float metal=step(kind,.5);
	float stone=step(.5,kind)*step(kind,1.5);
	float wood=step(1.5,kind)*step(kind,2.5);
	vec3 base=vec3(.43,.257,.14);
	base=mix(base,vec3(.47,.46,.42),metal);
	base=mix(base,vec3(.54,.49,.41),stone);
	base=mix(base,vec3(.61,.364,.195),wood);
	float wet=print_data.z;
	vec3 pigment=base*fresh*fresh*(1.-wet*.52);
	ALBEDO=mix(vec3(.004,.003,.002),pigment,smoothstep(.03,.42,fresh));
	METALLIC=metal*smoothstep(.15,.74,fresh)*.84;
	ROUGHNESS=mix(.86-.43*metal*sqrt(fresh),.31-.12*metal,wet);
	NORMAL_MAP=vec3(texel.xy,1.);
	NORMAL_MAP_DEPTH=.91;
	// Residual incandescent crescent cools after a discharge, even if a
	// second hit lands elsewhere before the first one is cold.
	float age=max(0.,elapsed-print_data.w);
	float heat=pow(1.-smoothstep(0.,.79,age),3.)*matter.r*(1.-wet*.81);
	EMISSION=vec3(4.,.56,.031)*heat*pow(fresh,2.35)*(.065+.91*metal+.19*wood);
	ALPHA=texel.a*(1.-smoothstep(.39,.499,max(abs(UV.x-.5),abs(UV.y-.5))));
}
