// Both the terraces and their captured outcrops belong to the same deposit.
// A gently dipping seam can run across several mounds without restarting.
uniform vec3 atmosphere = vec3(1., 0., 0.);
uniform sampler2D wash : repeat_enable, filter_linear_mipmap;

float elevation(vec3 p) {
	float lens = texture(wash, p.xz * .017).r;
	return p.y + .46 * sin(.14 * p.x) + .35 * sin(.12 * p.z) + .82 * lens;
}

float seam(float y, float spacing, float half_width) {
	float span = max(.037, .56 * fwidth(y));
	float edge = abs(mod(y, spacing) - spacing * .5);
	return (1. - smoothstep(half_width - span, half_width + span, edge)) * min(1., .84 / span);
}

vec3 bedding(float y) {
	float pale = seam(y, 7.71, .43) + seam(y + .74, 10.35, .21);
	float red = seam(y + .81, 5.77, 1.15);
	float fissure = seam(y + 1.21, 3.82, .106);
	vec3 stain = mix(vec3(.98,.88,.84), vec3(1.08,1.13,1.23), red);
	return mix(stain, vec3(1.19,1.55,1.81), min(pale,1.)) * (1. - .43 * fissure);
}

vec3 distant_air(float distance_weight) {
	vec3 haze = mix(vec3(.23,.239,.27), vec3(.124,.157,.201), atmosphere.y);
	return haze * distance_weight * (.062 + .34 * atmosphere.x);
}
