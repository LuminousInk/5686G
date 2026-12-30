shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D banner : source_color;
uniform float movement = 1.0;
uniform float unfurl : hint_range(0.,1.) = 1.;
void vertex() {
	float w = UV.x;
	float t = TIME * movement;
	float p = 6.4 * w - 1.5*t + 1.5*UV.y;
	float q = 12.7 * w - 2.9*t - .92*UV.y;
	float wave = .128*sin(p) + .046*sin(q);
	VERTEX.z += w*wave;
	VERTEX.y += w * (.034*sin(q)-.09);
	VERTEX.x = w * (1.46 - .06*abs(wave)) * unfurl;
	NORMAL = normalize(vec3(-(wave+w*(.819*cos(p)+.584*cos(q)))/1.46, .168*w*cos(p), 1.));
}
void fragment() {
	vec3 col = texture(banner,UV).rgb;
	float edge = min(min(UV.y,1.0-UV.y),1.0-UV.x);
	ALBEDO = col * (0.85 + 0.15*smoothstep(0.,.016,edge));
	ROUGHNESS = .93;
	SPECULAR = .17;
	BACKLIGHT = col*.26;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
