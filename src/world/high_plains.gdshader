shader_type sky;

// Sunflowers Pure Sky, Poly Haven. Its highest luminance is at (1229,267).
// Pull the photographic sun down to our light's actual elevation and keep
// that small area still, even while the banks on either side race past it.
uniform sampler2D weather_map : source_color, repeat_enable, filter_linear_mipmap;
uniform float sandstorm : hint_range(0.0,1.0) = 0.0;
uniform float fallout : hint_range(0.0,1.0) = 0.0;
const vec3 DUST = vec3(.89,.483,.135);

float grain(vec2 p) {
	vec3 v = fract(p.xyx*vec3(.1031,.1137,.0973));
	v += dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float value(vec2 p) {
	vec2 q = floor(p);
	vec2 t = fract(p);
	t = t*t*(3.-2.*t);
	return mix(mix(grain(q),grain(q+vec2(1.,0.)),t.x),
		mix(grain(q+vec2(0.,1.)),grain(q+1.),t.x),t.y);
}
float streak(vec2 p) {
	float sum = 0.;
	float gain = .54;
	for(int i=0;i<5;i++){
		sum += gain*value(p);
		p = mat2(vec2(1.61,-1.24),vec2(1.24,1.61))*p+17.7;
		gain *= .49;
	}
	return sum;
}
vec3 bank(vec3 d,vec3 sun,float a,float t,float mip) {
	vec2 meridian = normalize(sun.xz+vec2(0.,.0001));
	vec2 side = vec2(-meridian.y,meridian.x);
	// Translate the cloud deck tangent to the earth. The horizon never
	// rotates and a complete day of wind has no visible wrap seam.
	float speed = (1.-smoothstep(.86,.997,a))*max(d.y,0.);
	vec2 wind = vec2(sin(t*10.)*.248,sin(t*6.+.27)*.115);
	vec2 p = d.xz+wind*speed;
	float altitude = length(sun.xz)/max(sun.y,.14)*.935;
	float latitude = atan(max(d.y,.0)*altitude,max(.0001,length(p)));
	float longitude = atan(dot(side,p),dot(meridian,p)+.000001);
	vec2 uv = vec2(.60010+longitude/TAU,.5-latitude/PI);
	// A clipped solar disc in a reflected mip creates a broad hot spot.
	// Keep direct energy in the light and add the visible disc just once.
	vec3 photo = min(vec3(3.5),textureLod(weather_map,uv,mip).rgb);
	float bell = smoothstep(.062,.155,photo.b-photo.r);
	vec3 blue = photo*vec3(.565,.95,1.31);
	vec3 cream = photo*vec3(1.10,1.08,1.05);
	vec3 cloud = mix(cream,blue,bell);
	float contrast = smoothstep(.27,.9,(photo.r+photo.g)*.5);
	vec3 clear = mix(vec3(.12,.276,.462),vec3(.025,.10,.245),smoothstep(.075,.78,d.y));
	return mix(clear,cloud,mix(.61,.992,contrast));
}
void sky(){
	vec3 d = EYEDIR;
	vec3 sun = LIGHT0_ENABLED ? LIGHT0_DIRECTION : normalize(vec3(-.78,.485,-.37));
	float h = max(d.y,.0);
	float a = max(dot(d,sun),0.);
	// Use the engine's default 3600 s rollover as a period for the wind.
	float t = TIME*TAU/3600.;
	vec3 dust = mix(vec3(.529,.451,.384),vec3(.395,.476,.394),fallout);
	vec3 air = dust;
	if(d.y>-.004) {
		vec3 cumulus = bank(d,sun,a,t,AT_CUBEMAP_PASS?1.5:0.);
		float shell = smoothstep(.005,.168,h);
		air = mix(dust,cumulus,shell);
		if(!AT_CUBEMAP_PASS) {
			vec2 p = d.xz/(h+.17);
			vec2 high = vec2(.893*p.x+.45*p.y,-.45*p.x+.893*p.y);
			vec2 wisps = high*vec2(1.25,8.)+vec2(52.,33.);
			wisps += vec2(sin(t*16.)*.74,cos(t*9.)*.255);
			float cirrus = streak(wisps+.45*value(high*3.1));
			air += vec3(.243,.247,.26)*smoothstep(.58,.86,cirrus)*smoothstep(.16,.63,h);
			float veil = streak(p*vec2(.91,1.21)+vec2(sin(t*19.)*1.15,19.7));
			float low = (1.-smoothstep(.0,.175+.167*veil,h));
			air = mix(air,dust*vec3(1.14,1.052,.97),low*(.25+.45*veil));
			float wall = 1.-smoothstep(.11,.78,h+.17*veil);
			air = mix(air,DUST*(.75+.38*veil),sandstorm*(.47+.48*wall));
		}
		air += vec3(1.,.724,.469)*(.19*pow(a,7.)+.37*pow(a,91.));
		if(!AT_CUBEMAP_PASS){
			air += vec3(1.,.815,.586)*(4.2*pow(a,1450.)+20.*smoothstep(.999925,.999976,a))*(1.-sandstorm*.975);
		}
	}
	COLOR = mix(vec3(.206,.139,.092),air,smoothstep(-.22,.001,d.y));
}
