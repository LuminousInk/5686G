shader_type canvas_item;
render_mode unshaded;

// Project all 425 points of the fitted face through the held lens. Reuse
// the same UVs for display and mouse input. The metal and the glass remain
// in the 3D pass. Only the emissive phosphor is composited after upscaling.
uniform mat4 lens;
uniform float focal;
uniform vec2 glass;
uniform vec2 centre;
uniform vec2 sag;
uniform float crown;
uniform float power = 1.0;
uniform float jolt = 0.0;
uniform float clock = 0.0;

void vertex() {
	vec2 at = UV-.5;
	vec2 p = at*glass+vec2(centre.x,-centre.y);
	float depth = crown-dot(at*at,sag);
	vec3 hit = (lens*vec4(p.x,depth,p.y,1.)).xyz;
	VERTEX = vec2(hit.x,-hit.y)*focal/max(.035,-hit.z);
}

void fragment() {
	vec2 at = UV-.5;
	float far = dot(at,at);
	at *= 1.+far*.09;
	float open = clamp(power*1.35,0.,1.);
	at.y /= mix(.012,1.,open*open);
	at.x += sin(at.y*31.+clock*40.)*.003*jolt;
	at.y += .01*jolt*sin(clock*17.);
	at += .5;
	vec2 edge = min(at,1.-at);
	float mask = smoothstep(.004,.023,min(edge.x,edge.y));
	// Integrate a pixel footprint. The high-resolution page needs fewer
	// taps than drawing a screen copy and blur pyramid behind every glyph.
	vec2 extent = max(fwidth(at)*.245-TEXTURE_PIXEL_SIZE*.08,vec2(0.));
	vec2 d = vec2(extent.x,-extent.y);
	vec3 sample1 = texture(TEXTURE,at+extent).rgb+texture(TEXTURE,at-extent).rgb;
	vec3 sample2 = texture(TEXTURE,at+d).rgb+texture(TEXTURE,at-d).rgb;
	vec3 ink = (sample1+sample2)*.25;
	float line = 1.-.024*cos(at.y*180.*6.28318);
	float sweep = 1.+.05*smoothstep(.84,1.,fract(at.y-clock*.11));
	float beam = line*sweep*(1.+.012*sin(clock*41.));
	vec3 glow = ink*beam*vec3(1.,1.035,1.12);
	glow += vec3(1.,.55,.17)*(.010+.019*(1.-far*1.9));
	glow *= 1.-.18*smoothstep(.18,.49,far);
	glow += vec3(1.,.68,.24)*pow(1.-open,3.)*1.2;
	COLOR = vec4(glow,.97*mask*smoothstep(0.,.08,power));
}
