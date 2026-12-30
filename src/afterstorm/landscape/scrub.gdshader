shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, world_vertex_coords;
uniform vec3 wind;
uniform vec2 travel;
uniform float wet;
uniform vec3 foot;
uniform vec3 pressed[6];
varying vec3 pigment;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float variation = fract(dot(origin.xz, vec2(.154, .375)));
	float tip = UV.y;
	float front = sin(dot(travel - origin.xz, vec2(.24, .47))) + .51 * sin(dot(origin.xz - travel, vec2(.09,.22)));
	float sway = .07 * sin(2.51 * TIME + origin.x) + .28 * front;
	float speed = length(wind.xz);
	vec2 lean = wind.xz / max(speed, .1);
	float gust = min(.68, speed * .027 * (1. + sway));
	gust += .04 * sin(5.7 * TIME + 4. * origin.z + tip) * min(1., speed * .31);
	vec2 at = VERTEX.xz;
	float height = max(VERTEX.y - origin.y, .0);
	vec2 pushed = vec2(0.);
	float crushed = 0.;
	if (distance(origin, foot) < 8.) {
		vec2 away = origin.xz - foot.xz;
		float amount = 1. - smoothstep(.17, .75, length(away));
		pushed = away / max(.03, length(away)) * amount * .55;
		for (int i = 0; i < 6; i++) {
			float r = distance(pressed[i].xy, at);
			crushed = max(crushed, pressed[i].z * (1. - smoothstep(.13, .49, r)));
		}
	}
	VERTEX.xz += height * (tip * (lean * gust + pushed) + .48 * crushed * lean);
	VERTEX.y -= height * min(.9, (.39 * gust * gust + .074 * wet) * tip + .73 * crushed);
	pigment = pow(COLOR.rgb, vec3(2.2)) * (.83 + .4 * variation);
}

void fragment() {
	NORMAL = normalize(mix(NORMAL, mat3(VIEW_MATRIX) * vec3(.0,1.,.0), .72));
	ALBEDO = pigment * (1. - .34 * wet);
	ROUGHNESS = .91 - .48 * wet;
	SPECULAR = .17 + .13 * wet;
	AO = .46 + .54 * UV.y;
	BACKLIGHT = pigment * (.21 + .38 * UV.y);
}
