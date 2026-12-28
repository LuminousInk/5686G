shader_type canvas_item;

// Curves the page inside the tube and adds phosphor, beam and boot behaviour.
uniform sampler2D page : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float power = 1.0;
uniform float jolt = 0.0;
uniform float clock = 0.0;
uniform float rows = 274.0;

float grain(vec2 at) {
	return fract(sin(dot(at,vec2(12.9898,78.233)))*43758.5453);
}

void fragment() {
	vec2 at = SCREEN_UV-.5;
	float far = dot(at,at);
	at *= 1.0+far*.09;
	// Boot opens from a bright line, then settles.
	float open = clamp(power*1.35,0.0,1.0);
	at.y /= mix(.012,1.0,open*open);
	float tear = step(.985,grain(vec2(floor(at.y*46.0),floor(clock*24.0))));
	at.x += (tear*.05+sin(at.y*31.0+clock*40.0)*.006)*jolt;
	at.y += jolt*.05*sin(clock*17.0);
	at += .5;
	float inside = smoothstep(0.0,.012,at.x)*smoothstep(1.0,.988,at.x)*smoothstep(0.0,.016,at.y)*smoothstep(1.0,.984,at.y);
	vec3 ink = textureLod(page,at,0.0).rgb;
	vec3 bloom = textureLod(page,at,2.0).rgb*.20+textureLod(page,at,4.0).rgb*.22;
	float line = .90+.10*cos(at.y*rows*6.28318);
	float sweep = 1.0+.05*smoothstep(.86,1.0,fract(at.y-clock*.11));
	float hum = 1.0+.012*sin(clock*41.0);
	vec3 glow = (ink*line+bloom)*sweep*hum;
	glow += vec3(1.0,.60,.22)*(.006+.012*(1.0-far*2.2));
	glow += vec3(1.0,.7,.35)*(grain(at*vec2(811.0,577.0)+floor(clock*30.0))-.5)*(.008+.10*jolt);
	glow *= mix(1.0,.55,smoothstep(.16,.5,far));
	glow *= inside*smoothstep(0.0,.08,power);
	glow += vec3(1.0,.66,.28)*inside*pow(1.0-open,3.0)*step(.01,power)*1.2;
	COLOR = vec4(glow,1.0);
}
