// The shape of the dust front, shared by the marched wall and the cheap shell.
// "Ahead" is metres in front of the nose along the wall's heading; negative is inside the dust.
uniform sampler3D billow : repeat_enable, filter_linear;
uniform vec2 heading = vec2(0.0, -1.0);
uniform float front = -2000.0;
uniform float age = 0.0;
uniform float tall = 500.0;
uniform float build = 1.0;
uniform vec3 sun = vec3(0.0, 0.4, 1.0);
uniform vec3 sun_light : source_color = vec3(1.0, 0.80, 0.56);
uniform vec3 air : source_color = vec3(0.55, 0.60, 0.68);
uniform float bright = 1.0;
// Where a stroke is (across, height), and how bright it is right now.
uniform vec3 bolt = vec3(0.0);

const vec3 DUST_LIT = vec3(0.80, 0.405, 0.170);
const vec3 DUST_DEEP = vec3(0.200, 0.088, 0.036);

// x across the wall, y height, z ahead of the nose.
vec3 to_wall(vec3 p) {
	return vec3(dot(p.xz, vec2(-heading.y, heading.x)), p.y, dot(p.xz, heading) - front);
}

float rise(float across) {
	float a = across * 0.0011;
	float ragged = 0.90 + 0.09 * sin(a * 1.7 + 1.1) + 0.05 * sin(a * 5.9 + 0.4) + 0.05 * sin(a * 13.0);
	return tall * build * ragged * smoothstep(5200.0, 3000.0, abs(across));
}

// The bare form: bowed in plan, nose near the ground, shoulders leaning back.
float form(vec3 w) {
	float high = max(rise(w.x), 1.0);
	float h = clamp(w.y / high, 0.0, 1.4);
	float bow = -w.x * w.x / 11000.0 + 46.0 * sin(w.x * 0.0061 + 0.6) + 26.0 * sin(w.x * 0.0153 + 2.0);
	float lean = high * (0.05 * smoothstep(0.0, 0.10, h) - 0.50 * pow(h, 2.4));
	// The boils stand out ahead of the bare form, so it is set back by about their depth.
	float face = w.z - bow - lean + 62.0;
	float top = (w.y - high) * 0.8;
	// A rounded union of the face and the crown.
	vec2 k = max(vec2(face, top) + 70.0, 0.0);
	return length(k) + min(max(face, top), -70.0) - 0.0 * h;
}

// Boils climb the face and turn over at the crown.
vec3 churn(vec3 w) {
	return vec3(w.x, w.y - age * 5.5, w.z * 0.9 + age * 2.0 + w.y * 0.25);
}

// Three sizes of boil: hills, heads and knuckles. Each is domed with a sharp crease round it.
float lobes(vec3 w, float fine) {
	vec3 c = churn(w);
	float big = texture(billow, c / 1290.0 + 0.31).r;
	float mid = texture(billow, c.yzx / 520.0 + 0.7).r;
	float sum = big * 0.50 + mid * 0.32 + 0.09;
	if (fine > 0.01) sum += (texture(billow, c.zxy / 171.0).r - 0.5) * 0.17 * fine;
	if (fine > 0.86) sum += (texture(billow, c.yzx / 61.0 + 0.4).r - 0.5) * 0.10 * smoothstep(0.86, 1.0, fine);
	return sum;
}
