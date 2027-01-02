shader_type spatial;
render_mode cull_disabled;

// Select a true orthographic view of the original mesh in its local frame.
// The root stays put, even when viewed from the dam or the road below.
uniform sampler2D foliage : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D direction : filter_linear_mipmap, repeat_disable;
// Sun through the crown from behind, strongest at its ragged edge.
uniform float leaf_light : hint_range(0.0, 1.0) = 1.0;
varying vec3 through;

void vertex() {
	vec3 centre = vec3(0.,.5,0.);
	vec3 world = (MODEL_MATRIX * vec4(centre,1.)).xyz;
	vec3 eye = normalize(transpose(mat3(MODEL_MATRIX)) * (CAMERA_POSITION_WORLD-world));
	float heading = atan(eye.x,eye.z + .000001);
	float count = 32.;
	float start = 0.;
	float tilt = 0.;
	if (eye.y > .724) {
		count = 8.;
		start = 48.;
		tilt = 1.12;
	} else if (eye.y > .247) {
		count = 16.;
		start = 32.;
		tilt = .5;
	} else if (eye.y < -.247) {
		count = 8.;
		start = 56.;
		tilt = -.5;
	}
	float frame = mod(floor(heading * count / TAU + .5), count);
	float yaw = frame * TAU / count;
	frame += start;
	vec3 right = vec3(cos(yaw),0.,-sin(yaw));
	vec3 up = vec3(-sin(yaw)*sin(tilt),cos(tilt),-cos(yaw)*sin(tilt));
	VERTEX = centre + right * VERTEX.x + up * (VERTEX.y-.5);
	UV = (vec2(mod(frame,8.),floor(frame/8.)) + UV) / 8.;
}

void fragment() {
	vec4 texel = texture(foliage,UV);
	if (texel.a < .33) discard;
	vec3 local = texture(direction,UV).rgb*2.-1.;
	NORMAL = normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * local);
	ALBEDO = texel.rgb;
	ROUGHNESS = .94;
	through = vec3(1.24,1.13,.50) * mix(.50,.16,smoothstep(.33,.95,texel.a)) * leaf_light;
}

// The engine's own matt shading, written out because light() replaces it, plus what
// shines through: a little from any side, far more when the sun stands behind the
// leaf and the eye looks towards it.
void light(){
	vec3 halfway=normalize(VIEW+LIGHT);
	float nl=clamp(dot(NORMAL,LIGHT),0.,1.);
	float nv=max(abs(dot(NORMAL,VIEW)),1e-4);
	float nh=clamp(dot(NORMAL,halfway),0.,1.);
	float lh=clamp(dot(LIGHT,halfway),0.,1.);
	vec3 lit=LIGHT_COLOR*ATTENUATION;
	float graze=2.*lh*lh*ROUGHNESS-.5;
	float face=nl/PI*(1.+graze*pow(1.-nv,5.))*(1.+graze*pow(1.-nl,5.));
	float alpha=ROUGHNESS*ROUGHNESS;
	float spread=alpha/(1.-nh*nh+nh*nh*alpha*alpha);
	float mask=.5/mix(2.*nl*nv,nl+nv,alpha);
	float into=clamp(dot(-VIEW,LIGHT),0.,1.);
	into*=into;
	DIFFUSE_LIGHT+=lit*(face+through*(.22*(1.-nl)+3.3*into*into)/PI);
	SPECULAR_LIGHT+=lit*nl*spread*spread/PI*mask*(.04+.96*pow(1.-lh,5.))*SPECULAR_AMOUNT;
}
