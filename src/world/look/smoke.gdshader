shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
global uniform float look_dark;	// the story's night: see looks.gd
// A column of smoke on one tall card, leaning with the wind. UV runs up the column.
uniform sampler2D grime : repeat_enable, filter_linear_mipmap;
uniform vec3 dark : source_color = vec3(.14,.125,.11);
uniform vec3 lit : source_color = vec3(.47,.41,.33);
uniform float thick = .85;
varying float id;

void vertex() {
	id = fract(MODEL_MATRIX[3].x*.371+MODEL_MATRIX[3].z*.217)*13.;
	vec3 eye = CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz;
	vec3 side = normalize(cross(vec3(0.,1.,0.),eye));
	vec2 big = vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
	float up = VERTEX.y;
	float wide = mix(.16,1.,pow(up,.8));
	vec3 lean = vec3(.16,0.,.05)*up*sqrt(up)*big.y;
	POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(MODEL_MATRIX[3].xyz+side*VERTEX.x*big.x*wide+lean+vec3(0.,up*big.y,0.),1.);
}

void fragment() {
	float y = 1.-UV.y;
	float t = TIME*.035+id;
	float wide = mix(.16,1.,pow(y,.8));
	vec2 p = vec2((UV.x-.5)*wide,y*1.3);
	float a = texture(grime,p*vec2(.55,.45)+vec2(id,-t)).r;
	float b = texture(grime,p*vec2(1.3,1.0)+vec2(-id+a*.10,-t*1.9)).g;
	float c = texture(grime,p*vec2(3.1,2.5)+vec2(id*2.+b*.06,-t*3.1)).b;
	float x = (UV.x-.5)+(a-.5)*.5;
	float puff = b*.55+c*.25+a*.35;
	float e = texture(grime,p*vec2(6.3,5.1)+vec2(-id*3.,-t*5.)).r;
	puff = puff*.85+e*.15;
	float d = smoothstep(-.45,1.05,(1.-abs(x)*2.7)+(puff-.56)*1.5)*smoothstep(.5,.30,abs(UV.x-.5))*smoothstep(0.,.02,y)*smoothstep(1.,.25,y);
	float light = clamp(.5+(UV.x-.5)*-1.2+(puff-.5)*1.5,0.,1.);
	vec3 tone = mix(dark,lit,light*.7+.25*y);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	tone *= .30;
#else
	tone *= .72;
#endif
	ALBEDO = tone;
	ALBEDO *= look_dark;
	ALPHA = d*thick*(1.-.45*y);
}
