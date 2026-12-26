shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D rock : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 ridge;
void vertex(){
	ridge = VERTEX;
	POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX)*VERTEX,1.);
	// Reversed Z keeps the backdrop behind the playable hills and in front of sky.
	POSITION.z = POSITION.w * mix(.000001,.000002,UV.x);
}
void fragment(){
	vec3 n=normalize(cross(dFdx(ridge),dFdy(ridge)));
	if(dot(n,ridge)>0.) n=-n;
	float light=clamp(dot(n,normalize(vec3(.65,.42,.58))),0.,1.);
	vec2 uv=vec2(ridge.x+ridge.z,ridge.y)*.014;
	float detail=texture(rock,uv*.41).r;
	float strata=.5+.5*sin(ridge.y*.21+detail*4.+ridge.z*.008);
	vec3 distant=mix(vec3(.24,.205,.28),vec3(.58,.385,.316),light);
	vec3 near=mix(vec3(.17,.094,.048),vec3(.63,.365,.128),light);
	vec3 stone=mix(distant,near,UV.x)*(.54+.71*detail+.16*strata);
	vec3 haze=mix(vec3(.56,.49,.54),vec3(.49,.364,.275),UV.x);
	ALBEDO=mix(stone,haze,mix(.21,.07,UV.x)+.36*(1.-smoothstep(.04,.92,UV.y)));
}
