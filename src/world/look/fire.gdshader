shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A flame on a card that turns to the camera about its own height. Base of the quad is the base of the fire.
uniform sampler2D grime : repeat_enable, filter_linear_mipmap;
varying float id;

void vertex() {
	id = fract(MODEL_MATRIX[3].x*.731+MODEL_MATRIX[3].z*.317)*17.;
	vec3 eye = CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz;
	vec3 side = normalize(cross(vec3(0.,1.,0.),eye));
	vec2 big = vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
	POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(MODEL_MATRIX[3].xyz+side*VERTEX.x*big.x+vec3(0.,VERTEX.y*big.y,0.),1.);
}

void fragment() {
	float y = 1.-UV.y;
	float t = TIME+id;
	float a = texture(grime,vec2(UV.x*.42+id,UV.y*.30+t*.55)).r;
	float b = texture(grime,vec2(UV.x*.9-id,UV.y*.55+t*.95)).g;
	float x = (UV.x-.5)+(a-.5)*.55*y+(b-.5)*.22*y;
	float body = 1.-abs(x)/(.30*pow(1.-y,.55)*(.55+y*1.2)+.001);
	float f = clamp(body*1.1+(b-.5)*1.3+(a-.5)*.9-y*.55,0.,1.)*smoothstep(0.,.08,y)*smoothstep(1.,.8,y);
	vec3 c = mix(vec3(1.,.14,.015),vec3(1.,.52,.10),smoothstep(.1,.55,f));
	c = mix(c,vec3(1.,.70,.26),smoothstep(.7,1.1,f));
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO = c*smoothstep(0.,.35,f)*.95;
#else
	ALBEDO = c*smoothstep(0.,.35,f)*.95;
#endif
}
