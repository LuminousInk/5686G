shader_type fog;

// Dust in the air of the yard: a hard front, then gusts blowing through, thinner under the shed roof.
uniform sampler3D billow : repeat_enable, filter_linear;
uniform vec2 heading = vec2(0.0, -1.0);
uniform float front = -1000.0;
uniform float thick = 0.0;
uniform float gust = 0.5;
uniform float blown = 0.0;
uniform vec3 tint : source_color = vec3(0.5, 0.3, 0.15);
uniform vec3 glow : source_color = vec3(0.1, 0.05, 0.02);

void fog() {
	vec3 p = WORLD_POSITION;
	float behind = front - dot(p.xz, heading);
	vec3 way = vec3(heading.x, 0.0, heading.y) * blown;
	float big = texture(billow, (p - way) / vec3(150.0, 70.0, 150.0)).r;
	float small = texture(billow, (p - way * 1.4) / vec3(46.0, 26.0, 46.0)).r;
	float edge = smoothstep(0.0, 34.0, behind + (big - 0.5) * 34.0 - max(p.y - 6.0, 0.0) * 0.3);
	// Sheets and holes: this is what makes sight come and go.
	float sheets = mix(0.45, 1.0, gust) * smoothstep(0.26, 0.70, big * 0.62 + small * 0.38 + gust * 0.16);
	float d = thick * edge * mix(0.12, 1.75, sheets);
	// The roundhouse shed: nine bays in an arc, open to the turntable.
	float r = length(p.xz);
	float a = atan(p.x, -p.z);
	float bay = smoothstep(17.0, 23.0, r) * smoothstep(33.0, 32.0, r) * smoothstep(-0.79, -0.72, a) * smoothstep(0.96, 0.89, a) * smoothstep(7.5, 6.0, p.y);
	d *= mix(1.0, 0.20, bay);
	DENSITY = d;
	ALBEDO = tint;
	EMISSION = glow * mix(0.62, 1.35, sheets) * mix(1.0, 0.7, bay);
}
