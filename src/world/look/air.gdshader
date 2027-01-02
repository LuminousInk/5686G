shader_type sky;
// The sky baked by tools/look/open_sky.py, with a live sun and dry ground below the horizon.
uniform sampler2D open_sky : repeat_enable, filter_linear_mipmap;
uniform vec3 sun_colour = vec3(.78,.59,.38);
uniform vec3 ground : source_color = vec3(.46,.36,.27);
// A place may stain the same clouds: cast is the colour of the air, and under is the light fires throw up at the horizon.
uniform vec3 cast = vec3(1.);
uniform vec3 under = vec3(0.);
uniform float phone_power = 1.75;
// The sky it is turning from, while the land changes round you: at 1 only the sky above is left.
uniform sampler2D was_sky : repeat_enable, filter_linear_mipmap;
uniform float lift = 1.;	// how much more the sky lights the shade than it shows: the eye opens up there
uniform float below = .82;	// how bright the far haze is under the horizon
uniform vec3 was_cast = vec3(1.);
uniform vec3 was_under = vec3(0.);
uniform float turn = 1.;
uniform float stars = 0.;
uniform float spin = 0.;	// in the morning the same clouds come from the other side, with the sun
uniform float was_spin = 0.;
uniform vec3 blaze = vec3(0.);	// the evening's fire, along the horizon on the sun's side
uniform vec3 was_blaze = vec3(0.);

vec3 evening(vec3 way, vec3 to) {
	float side = .5+.5*dot(normalize(way.xz+vec2(1e-4)),normalize(to.xz+vec2(1e-4)));
	float up = max(way.y,0.);
	vec3 fire = mix(was_blaze,blaze,turn);
	// Yellow at the edge of the land, and redder as it climbs.
	return (fire*exp(-up*9.)+fire*vec3(.55,.20,.16)*exp(-up*3.2))*(.16+side*side*side);
}

// A few thousand of them, where the cloud lets them through.
vec3 starlight(vec3 way) {
	vec3 at = way*190.;
	vec3 cell = floor(at);
	vec3 h = fract(sin(vec3(dot(cell,vec3(127.1,311.7,74.7)),dot(cell,vec3(269.5,183.3,246.1)),dot(cell,vec3(113.5,271.9,124.6))))*43758.5453);
	float spot = 1.-smoothstep(.0,.30,length(at-cell-.5-(h-.5)*.4));
	vec2 from = vec2(atan(way.x,-way.z)/TAU+spin,clamp((90.-degrees(asin(clamp(way.y,-1.,1.))))/94.,.0005,.9995));
	vec3 c = textureLod(open_sky,from,1.).rgb;
	float clear = smoothstep(.02,.14,c.b-c.r);
	return mix(vec3(1.,.86,.72),vec3(.78,.88,1.),h.y)*spot*step(.985,h.x)*(.15+h.z*h.z)*clear*smoothstep(.02,.22,way.y);
}

vec3 stained(vec3 v, float up, vec3 tint, vec3 low) {
	vec3 c = (exp2(v*5.6)-1.)/16.;
	c = mix(c,vec3(dot(c,vec3(.3,.55,.15))),step(.001,abs(tint.r-1.)))*tint;
	return c+low*exp(-max(up,0.)*.085)*(.6+.8*v.g);
}

vec3 look(vec3 way, float lod) {
	float up = degrees(asin(clamp(way.y,-1.,1.)));
	vec2 at = vec2(atan(way.x,-way.z)/TAU,clamp((90.-up)/94.,.0005,.9995));
	// The seam behind the map edge must not pick a tiny mipmap.
	vec3 c = stained(textureLod(open_sky,at+vec2(spin,0.),lod).rgb,up,cast,under);
	if (turn<1.) {
		c = mix(stained(textureLod(was_sky,at+vec2(was_spin,0.),lod).rgb,up,was_cast,was_under),c,turn);
	}
	return c;
}

void sky() {
	vec3 c = look(EYEDIR,AT_CUBEMAP_PASS ? 3. : 0.);
	if (AT_CUBEMAP_PASS) c *= lift;
	vec3 soil = ground*.5;
	vec3 far = look(normalize(vec3(EYEDIR.x,.012,EYEDIR.z)),2.);
	c = mix(c,mix(far*below,soil*.55,smoothstep(0.,-.22,EYEDIR.y)),smoothstep(.004,-.012,EYEDIR.y));
	c += evening(EYEDIR,LIGHT0_DIRECTION)*smoothstep(-.10,0.,EYEDIR.y);
	if (stars>0. && !AT_CUBEMAP_PASS) c += starlight(EYEDIR)*stars*.35;
	if (!AT_CUBEMAP_PASS && LIGHT0_ENABLED) {
		float edge = acos(clamp(dot(EYEDIR,LIGHT0_DIRECTION),-1.,1.));
		c += sun_colour*60.*smoothstep(.0050,.0040,edge)*step(0.,EYEDIR.y);
	}
	// Break the last 8-bit steps of the map.
	c *= 1.+(fract(52.9829*fract(dot(FRAGCOORD.xy,vec2(.06711,.00584))))-.5)*.022;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Display space on phones, with the brightest cloud eased under white.
	c *= phone_power;
	COLOR = pow(c/(1.+c*.22),vec3(1./2.2));
#else
	COLOR = c;
#endif
}
