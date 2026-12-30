shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never;

varying float heat;
varying float seed;
varying float height;
uniform float rate = 1.0;
uniform bool spark = false;

void vertex() {
	float n = float(INSTANCE_ID);
	float a = n * 2.399963;
	float wrap = fract(n * 0.3819 + 0.253);
	float time = TIME * rate;
	seed = fract(n * 0.71973);
	if (spark) {
		float u = fract(n * 0.31365 + time * (0.24 + wrap * 0.3));
		float h = 0.17 + u * (1.2 + 1.4 * seed);
		vec2 wing = vec2(cos(a),sin(a)) * (0.05+wrap*0.19);
		wing += vec2(sin(5.*u+a)*0.106 - u*u*0.32,cos(9.*u+a*3.1)*0.068);
		VERTEX *= vec3(0.004+wrap*0.006,0.017+0.008*seed,0.004+wrap*0.006);
		VERTEX += vec3(wing.x,h,wing.y);
		heat = (1.0-smoothstep(0.16,0.91,u)) * smoothstep(0.02,0.18,u) * clamp(sin(u*7.+a)+.23,0.,1.);
		height = u;
	} else {
		float h = VERTEX.y + 0.5;
		float speed = time * (4.2+2.6*wrap);
		float life = (0.5+0.5*sin(speed+3.3*a));
		float wobble = sin(2.24*speed - h*6.6+a);
		float curl = cos(speed*1.24+a*4.0-h*7.4);
		float distance_out = n == 0.0 ? 0. : (0.07+0.21*seed);
		float size = (n == 0.0 ? 0.43 : 0.19+0.1*wrap)*(1.22-h*.97);
		float length_y = (0.52+life*.38+wrap*.25-distance_out)*(.89+.09*curl);
		vec2 p = VERTEX.xz*size;
		p += vec2(sin(a),cos(a))*distance_out*(1.12-h*.63);
		p += vec2(0.057*wobble - 0.076*h,0.067*curl)*h;
		VERTEX = vec3(p.x,0.124+h*length_y,p.y);
		heat = mix(.78,1.,life);
		height = h;
	}
}

void fragment() {
	float hot = 1. - smoothstep(0.12,0.9,height);
	float rim = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))),0.0,1.0);
	vec3 glow = mix(vec3(1.0,.067,.003),vec3(1.0,.58,.089),hot*hot);
	ALBEDO = glow*(spark ? 5.7 : 3.82);
	ALPHA = spark ? heat : heat * smoothstep(0.0,0.6,rim) * (0.32+0.4*hot) * (1.-smoothstep(.63,1.,height));
}
