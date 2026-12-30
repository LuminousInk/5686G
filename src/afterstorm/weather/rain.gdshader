shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
#include "../landscape/shelter.gdshaderinc"

uniform sampler2D elevation : repeat_disable, filter_nearest;
uniform vec4 motion;
uniform float patch;
uniform vec3 light; // day factor, discharge, power line
varying vec3 tone;
varying float cover;
varying float landing;

vec4 random_drop(float n) {
	vec4 p=fract(n*vec4(.1031,.11369,.16731,.1099));
	p+=dot(p,p.zwyx+37.17);
	return fract((p.xxyz+p.yyzw)*p.zywx);
}

float catchment(vec2 p) {
	if (max(abs(p.x),abs(p.y))>=56.) { return 0.; }
	vec2 bytes = textureLod(elevation,.5+p/112.,0.).rg;
	return dot(bytes,vec2(256.,1.))*(255./4096.)-1.;
}

void vertex() {
	vec4 seed=random_drop(float(INSTANCE_ID)+21.);
	vec4 size=random_drop(float(INSTANCE_ID)+7257.);
	float speed=mix(6.35,9.23,size.r);
	vec3 eye=CAMERA_POSITION_WORLD;
	// Recycle at the top of the column. The hash changes between drops.
	float cycle=motion.z*speed/15.+seed.z;
	vec2 cell=fract(seed.xy+floor(cycle)*vec2(.428371,.683731));
	vec2 rel=mod(cell*patch+speed*motion.xy-eye.xz+.5*patch,patch)-.5*patch;
	vec3 pos=vec3(eye.x+rel.x,14.5-15.*fract(cycle),eye.z+rel.y);
	float floor_y=catchment(pos.xz);
	float air=pos.y-floor_y;
	vec3 velocity=vec3(drift.x,-1.,drift.y)*speed;
	float bounce=max(0.,-air/speed);
	landing=step(air,.0);
	// A second fragment of the same drop rises for ~60 ms after impact.
	float launch=.39+size.z*.44;
	pos.y=floor_y+max(.0,air)+bounce*(launch-4.905*bounce);
	pos.xz+=bounce*((size.yw-.5)*1.13-velocity.xz*.88);
	float reach=length(pos-eye);
	float density=smoothstep(seed.w*.88,seed.w*.88+.14,motion.w);
	cover=density*(1.-smoothstep(patch*.27,patch*.5,reach))*smoothstep(.49,1.49,reach);
	cover*=step(.001,pos.y-floor_y)*exposure_at(pos,drift);
	vec3 v=(VIEW_MATRIX*vec4(pos,1.)).xyz;
	vec3 d=mat3(VIEW_MATRIX)*velocity;
	vec2 vertical=d.xy-d.z*v.xy/min(v.z,-.1);
	vec2 dir=normalize(vertical+.0001);
	vec2 right=vec2(dir.y,-dir.x);
	float pixel=max(.0001,-2.*v.z/(abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y));
	float width=max(.0016+.002*size.x,pixel*1.11);
	float duration=clamp(length(vertical)*.017,.047,.15)*(.76+.38*size.y);
	float span=mix(duration,max(width*2.5,.017),landing);
	float splash=mix(1.,1.45,landing);
	vec2 delta=dir*(UV.y-.5)*span+right*(UV.x-.5)*width*2.2*splash;
	v.xy+=delta;
	cover*=mix(.138,.41,size.w*size.w)*min(1.,.0091/width)*splash;
	cover*=smoothstep(.0,.075,air)*(1.-landing)+landing;
	cover*=step(.07,-v.z);
	float near_wire=length(vec3(max(.0,abs(pos.x)-7.25),pos.y-3.25,pos.z-1.5));
	float rim=light.b*exp(-.46*near_wire);
	tone=vec3(.69,.83,.98)*(.28+1.09*light.r+light.g*4.)+rim*vec3(2.2,1.3,.45);
	POSITION=PROJECTION_MATRIX*vec4(v,1.);
	if (cover<.004) { POSITION=vec4(-2.,-2.,-2.,1.); }
}

void fragment() {
	vec2 p=UV*2.-1.;
	float body=exp(-p.x*p.x*4.4);
	float taper=1.-smoothstep(.34,1.,abs(p.y));
	ALBEDO=tone;
	ALPHA=body*mix(taper*(.73+.26*p.y),exp(-3.*p.y*p.y),landing)*cover;
}
