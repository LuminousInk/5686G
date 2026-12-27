shader_type canvas_item;
render_mode unshaded;
uniform sampler2D relief : source_color,filter_linear_mipmap,repeat_disable;
uniform highp sampler2D heights : filter_linear,repeat_disable;
uniform bool survey;
uniform vec2 resolution;
uniform vec2 center;
uniform vec2 bearing;
uniform float pixels;
uniform float interval;
uniform vec3 channels[3];

float contour(float value,float period,float gradient) {
	float distance_m = abs(fract(value/period+.5)-.5)*period;
	float stroke = 1.-smoothstep(.18,1.04,distance_m/max(.001,gradient));
	return stroke*smoothstep(.0005,.006,gradient)*(1.-smoothstep(.15,.5,gradient/period));
}

// Use the same triangle diagonal as the height field and cursor readout.
float terrain_y(vec2 point) {
	vec2 q = clamp((point+vec2(4800.,7680.))/8.,vec2(0.),vec2(1022.999,2046.999));
	ivec2 cell = ivec2(q);
	vec2 f = fract(q);
	float east = texelFetch(heights,cell+ivec2(1,0),0).r;
	float south = texelFetch(heights,cell+ivec2(0,1),0).r;
	if (f.x+f.y<=1.) return texelFetch(heights,cell,0).r*(1.-f.x-f.y)+east*f.x+south*f.y;
	return texelFetch(heights,cell+ivec2(1,1),0).r*(f.x+f.y-1.)+east*(1.-f.y)+south*(1.-f.x);
}

void fragment() {
	vec2 screen = UV*resolution;
	vec2 d = (UV-.5)*resolution/pixels;
	vec2 p = center + vec2(dot(d,bearing),dot(d,vec2(-bearing.y,bearing.x)));
	vec2 unit = (p+vec2(2500.,14190.))/vec2(5000.,14589.);
	vec2 edge = min(unit,1.-unit);
	vec2 grid = mod(screen,vec2(48.));
	vec3 ink = vec3(.063,.102,.11);
	vec3 empty = mix(ink,vec3(.139,.177,.184),1.-step(1.,min(grid.x,grid.y)));
	vec3 paint = texture(relief,unit).rgb;
	vec2 coord = p+vec2(-960.,7360.);
	float altitude = terrain_y(coord);
	float gradient = length(vec2(dFdx(altitude),dFdy(altitude)));
	if(survey){
		paint *= 1.-mix(.245,.44,smoothstep(.12,.7,pixels))*contour(altitude,interval,gradient);
		paint *= 1.-.18*contour(altitude,interval*.2,gradient)*smoothstep(.22,1.45,pixels);
		vec2 dam = abs(coord-vec2(-711.,5305.));
		bool deck = abs(coord.x+707.)<16. && coord.y>5326.;
		if (dam.x<116. && dam.y<50. && altitude<24.5 && !deck) paint = vec3(.125,.51,.49);
		for(int i=0; i<3; i++){
			vec3 c = channels[i];
			float dx = coord.x-c.x;
			float bed = abs(coord.y-c.z-42.*sin(dx*.014)-7.*sin(dx*.039));
			float mask = (1.-smoothstep(315.,390.,abs(dx)))*(1.-smoothstep(12.,33.,bed));
			float wet = mask*(1.-smoothstep(-.05,.1,altitude-c.y));
			paint = mix(paint,vec3(.22,.475,.47),wet);
		}
	}
	COLOR = vec4(min(edge.x,edge.y)<0.?empty:paint,1.);
}
