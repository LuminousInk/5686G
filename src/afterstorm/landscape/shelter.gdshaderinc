// The bay polygons are segments of a fan. Trace the rain upwind to the
// pitched eave, leaving the shaft under each of the open skylights exposed.
uniform vec4 roof_layout; // inner radius, outer radius, start angle, arc length
uniform float bay_pitch;
uniform vec2 drift;
uniform vec4 sky_pulse;

// The projected sky lobe is broader than the direct near-ground arc.
// Sheltered surfaces retain only the scene's ambient fill.
vec3 storm_bounce(vec3 p, vec3 n, vec3 eye, vec3 albedo, float rough, float openness) {
	if (sky_pulse.w <= 0.) { return vec3(0.); }
	vec3 dir = normalize(sky_pulse.xyz - p);
	vec3 v = normalize(eye - p);
	float diffuse = clamp(.25 + .75 * dot(n, dir), 0., 1.);
	float shine = pow(max(dot(reflect(-v,n), dir), 0.), 8. + 48. * (1. - rough));
	return sky_pulse.w * vec3(.66, .79, 1.) * openness
		* (albedo * (.25 + 1.14 * diffuse) + vec3(.70 * shine * (1. - rough)));
}

float exposure_at(vec3 p, vec2 slope) {
	if (p.z > -6.0 || p.y > 8.2) { return 1.0; }
	float h = 6.90 + (length(p.xz) - roof_layout.x) * 0.087;
	vec2 q = p.xz - max(0.0, h - p.y) * slope;
	// A wind-skewed column reaches the underside at another radius.
	// One correction to the pitched roof height keeps the drip line aligned.
	if (dot(slope, slope) > .0) {
		h = 6.90 + (length(q) - roof_layout.x) * .087;
		q = p.xz - max(.0, h - p.y) * slope;
	}
	float r = length(q);
	if (r < roof_layout.x - 1.2 || r > roof_layout.y + 1.2) { return 1.; }
	float a = atan(q.x, -q.y) - roof_layout.z;
	float side = min(a, roof_layout.w - a) * r;
	// The front and rear gutters are straight chords spanning one 11°
	// bay. A quadratic cosine over this narrow interval is within .2 mm.
	float delta = abs(mod(a, bay_pitch) - .5 * bay_pitch);
	r *= (1. - .5 * delta * delta) / (1. - .125 * bay_pitch * bay_pitch);
	float border = min(min(r - roof_layout.x + .50, roof_layout.y + .55 - r), side);
	// A drop reaches the upper face and disappears within the 14 cm deck.
	h = 6.90 + (r - roof_layout.x) * .087;
	float under = smoothstep(-.42, .45, border) * smoothstep(.0, .14, h - p.y);
	float skylight = min(min(r - 22.0, 26.7 - r), (.5 * bay_pitch - .05235988 - delta) * r);
	return 1.0 - under * (1.0 - smoothstep(-.22, .23, skylight));
}
