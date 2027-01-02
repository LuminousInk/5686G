shader_type spatial;
render_mode cull_disabled, depth_draw_never;

// UV.y is metres along the track. Both tire rows sample the same field
// material as the ground underneath, with different tread phases.
uniform sampler2D grit : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D chips : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 point;

void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

void fragment() {
	vec3 soil = texture(grit,point.xz*.413).rgb;
	float grain = texture(chips,point.xz*.56).r;
	float u = abs(UV.x);
	float s = UV.y * 5.42 + u*.416;
	float land = 1.-smoothstep(.35,.468,abs(fract(s)-.5));
	float block = smoothstep(.03,.09,u)*(1.-smoothstep(.53,.675,u));
	float shoulder = smoothstep(.582,.693,u)*(1.-smoothstep(.721,.829,u));
	float bed = 1.-smoothstep(.596,.923,u+soil.b*.124);
	float ink = (.208*bed + .369*block*land + .223*shoulder);
	float v = smoothstep(.0,.136,UV2.x)*(1.-smoothstep(.72,.995,UV2.x));
	float life = smoothstep(.155,.531,.07+soil.g*1.33+.747*grain);
	ALBEDO = mix(vec3(.071,.036,.018),soil*.445,.72);
	ROUGHNESS = .93;
	ALPHA = ink*v*life*(1.-smoothstep(25.,54.,length(VERTEX)));
}
