shader_type spatial;
render_mode cull_disabled;
// Implicit joints in the bird's frame. +X is the right wing and -Z the bill.
// Custom data carries wing phase, flight blend, gaze, and signed amplitude.
// Sex changes the structural colour, wingbeat strength controls the upstroke.
varying float part;
varying float hen;
varying float shade;
varying vec3 feather;
uniform float damp = 0.;
uniform sampler2D vanes : repeat_enable, filter_linear_mipmap_anisotropic;

mat2 swing(float a) {
	float c=cos(a),s=sin(a);
	return mat2(vec2(c,s),vec2(-s,c));
}

void vertex() {
	float t=INSTANCE_CUSTOM.x;
	float air=INSTANCE_CUSTOM.y;
	float power=abs(INSTANCE_CUSTOM.w);
	float look=INSTANCE_CUSTOM.z;
	float facing=clamp(look,-1.,1.);
	hen=step(INSTANCE_CUSTOM.w,0.);
	part=floor(UV.x+.5);
	shade=clamp(COLOR.r*2.,.26,1.5);
	feather=VERTEX;
	float beat=sin(t);
	float under=air*smoothstep(.03,.56,air);
	float breathe=(1.-air)*(.002*sin(t)+.0011*cos(t*1.8));
	vec3 p=VERTEX;
	vec3 n=NORMAL;
	if (part>8.5 && part<9.5) {
		float side=sign(p.x);
		vec3 rest=vec3(UV.y,UV2);
		// A straight arm pushes air on the way down. The wrist folds
		// and the outer primaries lag the elbow on recovery.
		float a=power*(beat*.93+.20)+.07;
		float stretch=smoothstep(.116,.180,abs(p.x));
		float up=smoothstep(-.11,.62,cos(t));
		float lag=power*(sin(t-.71)*.42-cos(t)*.17)-.24*power*up;
		float back=stretch*(.44*power*up+.38*(1.-air));
		vec2 span=vec2(abs(p.x)-.026,p.y-.108);
		vec2 wrist=vec2(.109,.006);
		span=wrist+swing(lag*stretch)*(span-wrist);
		span=swing(a)*span;
		p.x=(.026+span.x)*side;
		p.y=.108+span.y;
		p.z+=max(0.,abs(VERTEX.x)-.10)*back;
		float cord=clamp((VERTEX.z+.044)*8.,0.,1.);
		p.y+=power*stretch*(cord-.23)*cos(t)*.032;
		n.xy=swing((a+lag*stretch)*side)*n.xy;
		p=mix(rest,p,air);
		vec3 folded=normalize(vec3(side*(1.-cord*.3),.56-.9*cord,.14));
		n=normalize(mix(folded,n,air));
	} else if (part>.5 && part<6.5) {
		vec3 pivot=vec3(0.,.124,-.069);
		if (part>3.5 && part<4.5) {
			mat2 jaw=swing(-.24*smoothstep(1.,1.7,abs(look)));
			p.yz=vec2(.139,-.10)+jaw*(p.yz-vec2(.139,-.10));
			n.yz=jaw*n.yz;
		}
		float neck=part<1.5 ? smoothstep(.104,.147,p.y)*.54 : 1.;
		float pitch=neck*(air*.285+.035*cos(t*.88)+.079*facing);
		mat2 tilt=swing(pitch);
		mat2 yaw=swing(facing*neck);
		p-=pivot;
		p.yz=tilt*p.yz;
		p.xz=yaw*p.xz;
		n.yz=tilt*n.yz;
		n.xz=yaw*n.xz;
		p+=pivot;
		p.z-=neck*air*.009;
	} else if (part>7.5 && part<8.5) {
		mat2 trim=swing(-.094*air+.079*(1.-air)*sin(t*.74)+.052*power*beat);
		p.yz=vec2(.087,.055)+trim*(p.yz-vec2(.087,.055));
		n.yz=trim*n.yz;
		p.x*=1.+smoothstep(.075,.236,p.z)*air*(.61+.4*power*beat);
	}
	if (part>9.5 || (part>6.5 && part<7.5)) {
		// Bend the ankle before drawing the whole leg under the tail.
		p.z+=under*smoothstep(.067,.083,.096-p.y)*.024;
		vec2 hip=vec2(.073,-.006);
		p.yz=hip+swing(-1.26*under)*(p.yz-hip);
		n.yz=swing(-1.26*under)*n.yz;
	} else {
		p.y+=breathe;
	}
	mat2 level=swing(air*(-.272+.021*power*beat));
	p.yz=vec2(.094,0.)+level*(p.yz-vec2(.094,0.));
	n.yz=level*n.yz;
	p.y-=under*beat*.005;
	VERTEX=p;
	NORMAL=normalize(n);
}

void fragment() {
	vec3 n=FRONT_FACING ? NORMAL : -NORMAL;
	float grazing=1.-abs(dot(n,VIEW));
	float belly=smoothstep(-.04,.068,feather.z)*.3+.7*(1.-smoothstep(.072,.124,feather.y));
	float slate=step(7.5,part);
	float throat=1.-smoothstep(-.076,-.02,feather.z);
	vec3 indigo=mix(vec3(.011,.016,.025),vec3(.014,.013,.032),throat);
	indigo+=vec3(.004,.024,.054)*(.5+.5*cos(grazing*9.+n.x*3.1+throat*2.))*(1.-slate*.66);
	vec3 dark=mix(indigo,vec3(.016,.018,.023),slate*.63);
	vec3 tawny=mix(vec3(.057,.039,.029),vec3(.19,.102,.058),max(throat,belly));
	vec3 base=mix(dark,mix(tawny,vec3(.041,.033,.031),slate*.9),hen);
	float rough=mix(.458,.53,slate)+hen*.116;
	// Maintain the shaft direction along each feather tract. Mips
	// integrate the barbules before they become smaller than a pixel.
	if (part<2.5 || (part>7.5 && part<9.5)) {
		vec3 place = feather;
		float pole = part<.5 ? .097 : (part<1.5 ? .113 : .143);
		float tube = atan(place.x,place.y-pole);
		vec2 co=vec2(tube*.3183,place.z*8.+.062*sin(tube*2.));
		if (part>1.5 && part<2.5) co*=vec2(1.5,1.6);
		if (part>7.5) co=vec2(place.x*5.6,place.z*(part>8.5 ? 4.48 : 1.78)-.53*abs(place.x));
		vec3 vane=texture(vanes,co).rgb;
		base*=clamp(.35+vane.r*1.25,.37,1.37);
		rough+=.18*(.55-vane.r);
		vec3 right=normalize(cross(n,abs(n.y)<.92 ? vec3(0.,1.,0.) : vec3(1.,0.,0.)));
		n=normalize(n+.48*(right*(vane.g-.5)+cross(n,right)*(vane.b-.5)));
	}
	if (part>2.5 && part<7.5 || part>9.5) {
		base=vec3(.019,.018,.016);
		rough=.36;
		if (part>4.5 && part<5.5) {
			base=vec3(.89,.57,.107);
			rough=.17;
		}
		if (part>5.5 && part<6.5) {
			base=vec3(.003,.002,.002);
			rough=.12;
		}
	}
	ALBEDO=base*shade*(1.-.15*damp);
	NORMAL=n;
	ROUGHNESS=rough*(1.-.22*damp);
	SPECULAR=part>4.5 && part<6.5 ? .41 : .204;
}
