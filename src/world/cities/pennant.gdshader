shader_type spatial;
render_mode cull_disabled;
uniform sampler2D weather : filter_linear_mipmap, repeat_enable;
uniform float side = 1.;
varying float shade;
void vertex(){
	float loose = UV.y*UV.y;
	float wind = TIME*1.17+side*3.1-UV.y*6.9;
	float fold = UV.x*21.1+UV.y*.84+loose*.56*sin(wind);
	float flute = sin(fold)*.062+sin(fold*2.1)*.021;
	VERTEX.z += flute*(.36+UV.y)+loose*(.16+.098*sin(wind));
	VERTEX.x += loose*.31*(.5+sin(wind*.47));
	VERTEX.y += loose*.067*sin(fold*.64);
	NORMAL = normalize(vec3(-(.32+UV.y)*cos(fold),loose*.18,1.));
	shade = .88+.12*sin(fold);
}
void fragment(){
	vec2 cloth = UV*vec2(1.,2.77);
	vec4 dust = texture(weather,cloth+vec2(.17,.38)*side);
	float seam = min(UV.x,1.-UV.x);
	float fray = (.048+.042*side)*smoothstep(.25,.76,dust.a)+.019*sin(73.*UV.x);
	float tear = 1.-smoothstep(.0,.014,abs(UV.x-(.5+side*.19)));
	if (UV.y>1.-fray-tear*.153 || seam<.008*smoothstep(.5,.91,dust.g)) discard;
	vec3 fabric = mix(vec3(.47,.35,.193),vec3(.274,.026,.012),step(.5,UV.x));
	vec2 star = cloth-vec2(.5,.53);
	float angle = atan(star.x,-star.y);
	float wedge = abs(mod(angle+.62832,1.25664)-.62832);
	float edge = .355*.30902/max(.29,cos(1.25664-wedge));
	if(cloth.y<1.035) fabric = mix(vec3(.018,.054,.102),vec3(.772,.583,.304),1.-smoothstep(edge-.014,edge,length(star)));
	fabric = mix(fabric,vec3(.14,.077,.032),.24*smoothstep(.45,.72,dust.r));
	ALBEDO=fabric*shade*(.55+.53*dust.g)*mix(.68,1.,smoothstep(.006,.019,seam));
	ROUGHNESS=.96;
}
