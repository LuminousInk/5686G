shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform vec3 cloth : source_color = vec3(0.65,0.51,0.35);
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap;
uniform float lift = 1.0;
uniform float seams = 2.0;
varying vec2 coordinates;

void vertex() {
	coordinates = UV;
	float sway = 0.006 * sin(VERTEX.x*2.3+VERTEX.y*3.0+TIME*1.16);
	sway += 0.003 * sin(TIME*3.51-VERTEX.z*4.2);
	VERTEX += NORMAL * lift * sway * sin(3.14159*UV.x) * sin(3.14159*UV.y);
}

void fragment() {
	vec2 u = coordinates;
	vec3 tex = texture(grain, u*vec2(1.16,0.94)).rgb;
	float base = dot(tex,vec3(0.29,0.53,0.18));
	float gap = abs(fract(u.x*seams+0.5)-0.5)/seams;
	float edge = min(min(gap,u.y),1.0-u.y);
	float hem = 1.0-smoothstep(0.009,0.012,edge);
	float stitch = (1.0-smoothstep(0.0003,0.0012,abs(edge-0.0075))) * step(0.29,fract((u.x+u.y)*172.0));
	float wet = smoothstep(0.0, 0.24, u.y + base*0.12);
	float weave = (sin(2130.0*u.y)+sin(3121.0*u.x)) * (0.018*clamp(1.-fwidth(u.x)*300.,0.,1.));
	vec3 color = cloth * (0.72+base*1.15+weave) * mix(0.55,1.0,wet) * (1.0-hem*0.28) + vec3(stitch*0.06);
	ALBEDO = color;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = .96;
	SPECULAR = .12;
	BACKLIGHT = color * 0.29;
}
