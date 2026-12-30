// Linear HDR sky. Keep the lens projection of the photographed cloud shapes
// intact. Suppress the source's low solar hotspot and scatter light from
// the actual 29 degree sun, preserving the measured source azimuth.
uniform sampler2D panorama : filter_linear_mipmap, repeat_enable;
uniform vec3 sun;

vec3 daylight_sky(vec3 d, vec2 advection, float lod) {
	vec2 axis = normalize(sun.xz);
	float facing = dot(d, sun);
	vec3 ray = normalize(d - vec3(advection.x, 0., advection.y) * max(.0, d.y) * (1. - smoothstep(.48, .99, facing)));
	float angle = atan(dot(ray.xz, vec2(-axis.y, axis.x)), dot(ray.xz, axis) + .000001);
	float el = asin(clamp(ray.y, 0., 1.));
	vec2 st = vec2(.595703 + angle / TAU, .5 - el / PI);
	vec3 sky = textureLod(panorama, st, lod).rgb;
	// Evening Road's source is just above a cloud break at +10.02 deg.
	float gap = length(vec2(angle, el - .17487));
	float source = (1. - smoothstep(.03, .62, gap)) * .23;
	sky /= 1. + source * max(0., sky.g - 1.1);
	// Henyey-Greenstein phase lobe with g = .86. The sharp solar disc
	// itself is only added in the display pass to avoid duplicate glints.
	float mie = .02072 / pow(max(.0196, 1.7396 - 1.72 * facing), 1.5);
	float horizon = exp(-14. * abs(d.y));
	sky *= mix(vec3(.72, .84, .98), vec3(1.15, .94, .78), smoothstep(.18, 1., facing));
	sky += vec3(1., .74, .48) * (.79 * mie + horizon * .32);
	sky = mix(vec3(.19, .14, .098), sky, smoothstep(-.09, .006, d.y));
	return sky;
}
