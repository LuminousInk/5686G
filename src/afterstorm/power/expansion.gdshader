shader_type spatial;
render_mode cull_front, unshaded, depth_draw_never, depth_test_disabled, blend_premul_alpha, fog_disabled;

uniform sampler2D scene : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler3D eddies : filter_linear, repeat_enable;
uniform vec4 vent; // age in seconds, duration, length, spread
uniform vec3 lift; // buoyancy and crosswind at the expanded end
uniform vec4 illumination; // light arriving in jet space + diffuse sky
uniform float seed;
uniform int budget = 14;
varying vec3 start;
varying vec3 ray_end;

void vertex() {
	// The physical drain sits at local zero. Local +Y is the nozzle axis.
	start = (inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz;
	ray_end = VERTEX;
}

// Expanding, decelerating phase front. Nearest the lip the vapour is
// superheated and transparent. It condenses as it entrains colder air.
float cloud_at(vec3 p) {
	float age = vent.x;
	float q = p.y/vent.z;
	if (q<.0 || q>=1.) { return .0; }
	float transit = .22*q+.81*q*q;
	float time = age-transit;
	if (time<.0 || time>vent.y+.21) { return .0; }
	float rate = smoothstep(.0,.11,time)*(1.-smoothstep(vent.y-.23,vent.y+.21,time));
	float spray = .82+.12*sin(11.3*time+seed)+.06*sin(24.7*time);
	float plume = .071+vent.w*q*(1.+.16*sin(33.*transit-14.*age+seed*23.));
	vec3 x = p-lift*transit*transit;
	vec3 n = vec3(x.x, (transit-age)*2.18, x.z);
	vec3 a = textureLod(eddies,n*.31+vec3(.01,seed,.13*age),.0).xyz;
	vec3 warp = (a-.5)*(.127+.93*q);
	vec3 b = textureLod(eddies,n*.84+warp*.49+vec3(seed,-age*.1,.2),.0).xyz;
	vec3 detail = textureLod(eddies,n*2.53+warp*.56+b.gbr*.082-age*.093,.0).xyz;
	x.xz += (warp.rb+.29*(b.br-.5))*(.16+q);
	float rho = length(x.xz) / plume;
	float swirl = (.92*a.r+.47*b.b-.48*a.g-.29*b.g);
	float erosion = (.64*(swirl-.21)+.36*(detail.r-.7*detail.g-.32))*(.5+.5*q);
	float body = 1.-smoothstep(.16,1.19,rho-erosion);
	float broken = smoothstep(.11,.65,swirl+.31*(1.-q)+.58*(detail.b-.54));
	float water = smoothstep(.001,.018,q)*(1.-smoothstep(.41,1.,q));
	return body * water * rate * spray * (.074+.926*broken) * (7.3/(.62+q*3.8));
}

void fragment() {
	float z = textureLod(scene,SCREEN_UV,0.).r;
	vec4 h = INV_PROJECTION_MATRIX * vec4(SCREEN_UV*2.-1.,mix(CLIP_SPACE_FAR,1.,z),1.);
	float far_m = z<=.00001 ? 340. : length(h.xyz) / max(.000001,h.w);
	vec3 d = normalize(ray_end-start);
	vec3 inv_d = 1./(d+vec3(.000001));
	vec3 side = vec3(1.91,0.,1.91);
	vec3 a = (-side-start)*inv_d;
	vec3 b = (vec3(1.91,vent.z,1.91)-start)*inv_d;
	vec3 in_m = min(a,b);
	vec3 out_m = max(a,b);
	float first = max(.01,max(max(in_m.x,in_m.y),in_m.z));
	float last = min(far_m,min(min(out_m.x,out_m.y),out_m.z));
	if (last<=first) { discard; }
	// Centre the non-uniform integration on the axis. This resolves the
	// narrow supersonic core without sampling the whole proxy at that rate.
	float mid = clamp(-dot(start.xz,d.xz)/max(.000001,dot(d.xz,d.xz)),first,last);
	float span = last-first;
	float bias = min(.77,.22+max(.0,(start.y+mid*d.y)/vent.z));
	float j = fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
	float transmit = 1.;
	vec3 colour = vec3(.0);
	vec3 sunlight = illumination.xyz;
	float against = pow(max(.0,dot(sunlight,d)),4.);
	float from = first;
	for (int i=0;i<22;i++) {
		if (i>=budget || transmit<.016) {break;}
		float s = float(i+1)/float(budget);
		float pivot = clamp((mid-first)/span,.16,.84);
		float f = s<pivot ? s/pivot-1. : (s-pivot)/(1.-pivot);
		float t = mix(f*abs(f),f,bias);
		float to = mid+t*(t<.0 ? mid-first : last-mid);
		float step_m = to-from;
		vec3 p = start+d*mix(from,to,.38+.24*j);
		float sigma = cloud_at(p);
		if (sigma>.0001) {
			float shade = sigma*.097;
			if (budget>12) { shade=cloud_at(p+sunlight*.24)*.17; }
			float scatter = 1.-exp(-step_m*sigma);
			vec3 light = vec3(.66,.746,.849)*(.17+.67*illumination.w);
			light += vec3(.88,.83,.71)*exp(-shade)*(.34+against)*illumination.w;
			light += vec3(.64,.31,.103)*(.17+.13*vent.w)*exp(-.8*p.y);
			colour += light*transmit*scatter;
			transmit *= 1.-scatter;
		}
		from = to;
	}
	ALBEDO = colour;
	ALPHA = 1.-transmit;
}
