shader_type spatial;
render_mode depth_draw_never, cull_back;
global uniform float look_dark;	// the story's night: see looks.gd
// One cell of daub.png on a quad set a finger off the wall. INSTANCE_CUSTOM.x is the cell, COLOR the paint.
uniform sampler2D daubs : filter_linear_mipmap_anisotropic;
uniform sampler2D grime : repeat_enable, filter_linear_mipmap;
varying vec2 at;
varying vec2 spot;

void vertex() {
	float cell = round(INSTANCE_CUSTOM.x);
	at = (UV+vec2(mod(cell,4.),floor(cell/4.)))/vec2(4.,2.);
	spot = (MODEL_MATRIX*vec4(VERTEX,1.)).xy*.35+(MODEL_MATRIX*vec4(VERTEX,1.)).z*.35;
}

void fragment() {
	vec2 d = texture(daubs,at).ra;
	float worn = texture(grime,spot).g;
	ALBEDO = COLOR.rgb*(.72+.35*d.x)*(.8+.35*worn);
	ALBEDO *= look_dark;
	ALPHA = clamp(d.y*1.15,0.,1.)*smoothstep(.16,.42,worn+.14)*COLOR.a;
	ROUGHNESS = .72;
	SPECULAR = .3;
}
