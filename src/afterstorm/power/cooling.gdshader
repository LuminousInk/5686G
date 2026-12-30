shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
varying float heat;
varying vec2 radial;
varying float half_len;

void vertex() {
	heat=INSTANCE_CUSTOM.a;
	vec3 pos=MODELVIEW_MATRIX[3].xyz;
	vec3 v=mat3(VIEW_MATRIX)*INSTANCE_CUSTOM.rgb;
	float length_m=max(.001,-pos.z);
	vec2 velocity=v.xy+pos.xy/length_m*v.z;
	vec2 tangent=normalize(velocity+vec2(.0001));
	vec2 side=vec2(tangent.y,-tangent.x);
	float pixel=2.*length_m/(abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y);
	float width=max(.014,pixel*2.1);
	float span=min(length(velocity)*.019,.32);
	half_len=span*.5/width;
	radial=(UV*2.-1.)*vec2(1.,1.+half_len);
	vec2 offset=width*(tangent*(radial.y-half_len)+side*radial.x);
	pos.xy+=offset;
	POSITION=PROJECTION_MATRIX*vec4(pos,1.);
}

void fragment() {
	vec2 v=vec2(radial.x,max(.0,abs(radial.y)-half_len));
	float radius=dot(v,v);
	vec3 hue=mix(vec3(.95,.09,.007),vec3(1.,.66,.22),pow(heat,2.2));
	float end=smoothstep(-half_len-.6,half_len+.3,radial.y);
	float tail=exp(-radius*19.)*(2.+3.5*end)+.66*exp(-4.*radius);
	ALBEDO=tail*hue*heat;
	ALPHA=min(1.,heat*1.5);
}
