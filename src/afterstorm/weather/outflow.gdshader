shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, blend_premul_alpha;

uniform sampler2D z_buffer : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler3D turbulent : repeat_enable, filter_linear;
uniform vec3 light_from;
uniform vec3 flash_center;
uniform vec4 air; // front position in metres, age, loaded dust fraction, sky light
uniform vec2 conditions; // cloud fraction and pulse
uniform int samples = 20;

const vec2 bearing = vec2(.316227766,.948683298);
const vec2 side = vec2(.948683298,-.316227766);

void vertex() {
	POSITION = vec4(VERTEX.xy,1.,1.);
}

// x along the incoming ridge. z measured downwind from its fast lower edge.
// The elevated rear of the wall rolls upwards, entraining an independent
// field of small billows. The surface is bounded at both ends, even in a shaft.
float field(vec3 p, out float facing, out float density) {
	float top = max(p.y,0.);
	vec3 flow = vec3(p.x-.72*air.y, top-3.4*air.y, p.z+2.71*air.y);
	vec3 a = textureLod(turbulent, flow*vec3(.006,.0073,.0067),0.).xyz;
	float curl = a.b-.5;
	vec3 ridge = vec3(p.x-1.3*air.y, p.y-3.7*air.y-13.*curl, p.z+2.2*air.y+16.*curl);
	vec3 b = textureLod(turbulent,ridge*.0235 + a.xzy*.116,0.).rgb;
	float ceiling = 78.+42.*a.r+38.*a.b+11.*b.r;
	float extrusion = 37.*(a.r-.42)+17.*(a.b-.5)+17.*(b.r-.34)-8.*b.g;
	float shelf = top*(.14+.0046*top);
	float lead = p.z+shelf-extrusion+6.*sin(.035*p.x+.1*air.y);
	float nose = 1.-smoothstep(-10.,3.2,lead);
	float tail = smoothstep(-141.,-74.,p.z+.52*top+18.*a.g);
	float column = nose*tail*(1.-smoothstep(ceiling-16.,ceiling,top));
	float base = exp(-.073*top);
	float wisps = max(0.,a.r*.84+b.r*.67-b.g*.27+.17*a.g-.22);
	density = column*(.24+.76*wisps);
	facing = clamp(.55+lead*.027+.19*(b.r-.6),0.,1.);
	return density*(.026+.037*base);
}


vec2 cut(float p, float d, float low, float high) {
	float axis = abs(d)<.00001 ? (d<0.?-.00001:.00001) : d;
	vec2 hit = (vec2(low,high)-p)/axis;
	return vec2(min(hit.x,hit.y),max(hit.x,hit.y));
}


void fragment() {
	vec2 uv = SCREEN_UV;
	float depth = textureLod(z_buffer,uv,0.).r;
	vec4 h = INV_PROJECTION_MATRIX*vec4(uv*2.-1.,mix(CLIP_SPACE_FAR,1.,depth),1.);
	vec3 view = h.xyz / max(.000001,h.w);
	vec3 ray = normalize(mat3(INV_VIEW_MATRIX)*view);
	float end = depth<=.000001 ? 650. : min(650.,length(view));
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 pos = vec3(dot(eye.xz,side),eye.y,dot(eye.xz,bearing)-air.x);
	vec3 way = vec3(dot(ray.xz,side),ray.y,dot(ray.xz,bearing));
	vec2 planes = cut(pos.z,way.z,-232.,50.);
	vec2 heights = cut(pos.y,way.y,-.48,170.);
	float entry = max(1.45,max(planes.x,heights.x));
	float exit_point = min(end,min(planes.y,heights.y));
	if (entry>=exit_point) { discard; }
	float span = exit_point-entry;
	int count = min(samples,max(5,int(ceil(span*.184))));
	float dt = span/float(count);
	float noise = fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
	float t = entry+dt*mix(.365,.635,noise);
	float hemi = dot(ray,light_from);
	// Henyey-Greenstein with forward g = .46. A small backward lobe
	// keeps the leading edge legible through indirect skylight.
	float phase = .7884*inversesqrt(pow(max(.05,1.2116-.92*hemi),3.));
	vec3 across = vec3(dot(light_from.xz,side),light_from.y,dot(light_from.xz,bearing));
	float transmit = 1.;
	vec3 color = vec3(0.);
	for (int i=0;i<28;i++) {
		if (i>=count || transmit<.027) { break; }
		vec3 p = pos+way*t;
		float face;
		float body;
		float sigma = field(p,face,body);
		if (sigma>.00006) {
			float altitude = smoothstep(0.,114.,p.y);
			float shade = .61*body;
			if (samples>15) {
				float ignore_a;
				float ignore_b;
				shade = field(p+across*14.,ignore_a,ignore_b)*23.;
			}
			float direct = exp(-2.*shade)*(.29+.57*face)*(.18+.82*phase);
			float indirect = mix(.61,.74,altitude)+.26*face;
			vec3 mineral = mix(vec3(.558,.379,.221),vec3(.78,.646,.427),altitude);
			vec3 light = mineral*(vec3(.89,.92,1.08)*indirect+vec3(1.2,1.,.81)*direct);
			light *= mix(.128,1.05,air.w)*(1.-conditions.x*.39);
			if (conditions.y>.002) {
				// The channels light the sand from within, filtered through
				// iron oxide. A strike in the next bay casts a short bright lobe.
				vec3 to_arc = flash_center-(eye+ray*t);
				float scatter = 1. / (1. + dot(to_arc,to_arc)*.00114);
				float lobe = pow(max(0.,dot(ray,normalize(to_arc))),6.);
				light += vec3(.56,.545,.66)*conditions.y*scatter*(.56+1.42*lobe);
			}
			float haze = smoothstep(54.,385.,t);
			light = mix(light,vec3(.57,.53,.49)*(.17+.85*air.w),.35*haze);
			float segment = 1.-exp(-sigma*air.z*dt);
			color += transmit*segment*light;
			transmit *= 1.-segment;
		}
		t += dt;
	}
	ALBEDO = color;
	ALPHA = 1.-transmit;
}
