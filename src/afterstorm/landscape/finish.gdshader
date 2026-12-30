shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "shelter.gdshaderinc"

uniform sampler2D pigment : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D wash : filter_linear_mipmap, repeat_enable;
uniform sampler2D irradiance : filter_linear, repeat_disable;
uniform vec3 weather = vec3(0., 0., 3.6);
uniform vec3 tint = vec3(1.);
uniform int finish;
uniform float tile_m;
uniform float metal;
uniform float gloss;
uniform bool deck;
uniform float hall_light;
varying vec3 point;
varying vec3 outward;
varying vec2 metres;
varying float shift;
varying vec3 aperture;

const int BRICK = 1;
const int ROCK = 2;
const int TIE = 3;
const int BED = 4;
const int CROWN = 5;
const int PAINT = 6;
const int ROOF = 7;

// Cosine-weighted form factor of a finite patch, approximated by a disk
// with the same projected area. The source normal points into the room.
float window_share(vec3 ray, vec3 n, vec3 axis, float area) {
	float distance2 = max(.001, dot(ray, ray));
	float facing = max(dot(ray, n), .0) * max(dot(-ray, axis), .0);
	return facing * area / (distance2 * (area + PI * distance2));
}

vec3 daylight_in_hall(vec3 p, vec3 n) {
	// The EXR contains the warm bounce of the late sun. Add diffuse light
	// entering through the doors, roof slots and surviving high lights.
	float angle = roof_layout.z + .5 * bay_pitch;
	vec2 forward = vec2(sin(angle), -cos(angle));
	float c = cos(bay_pitch);
	float s = sin(bay_pitch);
	mat2 turn = mat2(vec2(c, s), vec2(-s, c));
	vec3 shares = vec3(0.);
	for (int i = 0; i < 9; ++i) {
		vec3 axis = vec3(forward.x, 0., forward.y);
		shares.x += window_share(axis * 17.92 + vec3(0.,2.55,0.) - p, n, axis, 15.8);
		shares.y += window_share(axis * 24.35 + vec3(0.,7.45,0.) - p, n, vec3(0.,-1.,0.), 9.49);
		shares.z += window_share(axis * 31.85 + vec3(0.,4.64,0.) - p, n, -axis, 5.23);
		forward = turn * forward;
	}
	float r = length(p.xz);
	float yard = (1. - smoothstep(17.87, 18.32, r)) * (.23 + .77 * max(.0, dot(-p.xz / max(1.,r), n.xz)));
	vec3 fill = vec3(.79,.69,.54) * shares.x + vec3(.81,1.01,1.39) * shares.y;
	fill += vec3(.95,1.08,1.30) * shares.z + vec3(.31,.31,.34) * yard;
	float room = (1. - smoothstep(31.85,32.1,r)) * (1. - smoothstep(6.92,7.11,p.y));
	return min(vec3(.49), fill * room) * hall_light;
}

void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	outward = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	aperture = vec3(0.);
	if (hall_light > .0) {
		aperture = daylight_in_hall(point, outward);
	}
	metres = UV;
	shift = .5;
	if (finish == BRICK || finish == ROCK || finish == BED) {
		// Project along the actual radial wall. The long ca. 14 m return
		// walls cross several oblique compass sectors without stretching.
		if (abs(outward.y) < .76) {
			TANGENT = normalize(cross(vec3(0., 1., 0.), outward));
			BINORMAL = cross(outward, TANGENT);
			metres = vec2(dot(point, TANGENT), -point.y);
		} else {
			TANGENT = vec3(1., 0., 0.);
			BINORMAL = vec3(0., 0., -1.);
			metres = point.xz;
		}
	}
	if (finish == TIE) {
		// The original beam UVs are metric. Derive a constant seed for each
		// sleeper from the start of its long axis and vary the wood cut.
		vec3 root = VERTEX - TANGENT * UV.x - BINORMAL * (1. - UV.y);
		shift = fract(dot(round(root * 12.), vec3(.157, .21, .313)));
		if (abs(outward.y) > .7) {
			metres = vec2(UV.y + shift * 1.36, UV.x + shift * 2.1);
			vec3 tmp = TANGENT;
			TANGENT = -BINORMAL;
			BINORMAL = -tmp;
		} else {
			metres += vec2(shift, 0.);
		}
	}
}

void fragment() {
	vec2 st = metres / tile_m;
	vec3 n = abs(outward);
	vec2 projected = n.y > .74 ? point.xz : vec2(point.x - point.z * sign(outward.x), -point.y);
	vec3 smear = texture(wash, projected * vec2(.091, .013)).rgb;
	float patina = texture(wash, projected * .16 + .19).b;
	vec3 col = texture(pigment, st).rgb;
	vec3 detail = texture(arm, st).rgb;
	vec3 bump = texture(relief, st).rgb;
	float occlusion = detail.r;
	float metallic = clamp(detail.b + metal, 0., .93);
	float rough = clamp(detail.g - gloss, .16, .95);
	float strength = .78;
	vec3 base = col * tint;
	float sky = exposure_at(point, drift);
	float wet = weather.x * sky;
	float streak = smoothstep(.41, .81, smear.r + .16 * patina);
	float contact = (1. - smoothstep(.0, .42, point.y + smear.r * .18)) * (1. - n.y);
	float rust = clamp(.53 * (1. - detail.b) + .52 * smear.r, 0., 1.);
	if (finish == BRICK || finish == ROCK) {
		float salts = smoothstep(.69, .94, .81 * smear.r + .26 * patina);
		float leak = .58 * streak * (1. - n.y);
		base = mix(base * (1. - leak), vec3(.37, .32, .25), .45 * salts);
		if (hall_light > .0 && finish == BRICK && length(point.xz) > 31. && dot(point.xz, outward.xz) < -23.) {
			// Old limewash below the clerestories. Water running off the
			// glazing and abrasion near the lower courses have stripped it.
			float loss = smoothstep(.43, .77, .65 * smear.r + .23 * patina + .29 * detail.g);
			float stripe = smoothstep(1.20, 1.56, point.y) * (1. - smoothstep(3.24, 3.29, point.y));
			float bond = smoothstep(.35, .89, occlusion);
			vec3 lime = vec3(.45,.39,.29) * (.51 + .52 * bond);
			base = mix(base, lime, .67 * stripe * (1. - .82 * loss));
		}
		base *= 1. - .52 * contact;
		if (finish == ROCK) { strength = 1.85; }
	} else if (finish == TIE) {
		float across = abs(fract(UV.x * .37 + shift) - .5);
		float tar = smoothstep(.25, .88, smear.r + .12 * across);
		base *= (.64 + .62 * shift) * (1. - .57 * tar);
		rough += .09 + .17 * patina;
		strength = .91;
	} else if (finish == BED) {
		// Coal dust and fine iron oxide collect between the stones.
		base *= .73 + .48 * patina;
		base += vec3(.064, .022, .006) * streak;
		occlusion = .19 + .81 * occlusion;
		strength = .82;
	} else if (finish == CROWN) {
		// Only the running face of a used rail is burnished.
		float offset = abs((deck ? UV.x : (1. - UV.y)) - .041);
		float wear = smoothstep(.85, .99, outward.y) * (1. - smoothstep(.022, .044, offset + .007 * patina));
		float worn = .77 + .22 * smear.r - .16 * patina;
		base = mix(base, vec3(.63, .62, .595) * worn, wear);
		rough = mix(rough, .22 + .14 * patina, wear);
		metallic = mix(metallic, .87, wear);
		strength = mix(.74, .13, wear);
	} else if (finish == PAINT) {
		float damage = smoothstep(.68, .79, .57 * rust + .38 * smear.r + .17 * patina + .14 * contact);
		vec3 primer = tint * (.60 + .47 * smear.r + .32 * col.r);
		base = mix(primer, col * vec3(.96, .83, .61), damage);
		metallic *= .38 + damage * .6;
		rough -= .1 * (1. - damage);
	} else if (finish == ROOF) {
		rough = .82;
		metallic = .18;
		base *= .55 + .64 * patina;
	} else {
		base *= .69 + .41 * streak + .24 * patina;
		metallic *= 1. - .50 * streak;
		base *= 1. - .45 * contact;
	}
	// A downward face stays dry. Porous surfaces darken before the film
	// becomes continuous. Wind drives rivulets down the upright surfaces.
	wet *= clamp(.22 + .95 * outward.y + (1. - n.y) * .80 * streak, 0., 1.);
	base *= 1. - wet * mix(.43, .12, metallic);
	rough = mix(rough, .13 + .09 * patina, wet * wet);
	ALBEDO = clamp(base, vec3(.004), vec3(1.));
	ROUGHNESS = clamp(rough, .09, .99);
	METALLIC = metallic;
	AO = occlusion;
	NORMAL_MAP = bump;
	NORMAL_MAP_DEPTH = strength;
	float diffuse = clamp(weather.z * .2331, 0., 1.);
	vec3 indirect = texture(irradiance, UV2).rgb * weather.z;
	indirect += aperture * diffuse * (.55 + .86 * diffuse);
	EMISSION = indirect * ALBEDO * occlusion * (1. - .68 * metallic);
	if (sky_pulse.w > 0.) {
		float overhead = exposure_at(point, vec2(0.));
		EMISSION += storm_bounce(point, outward, CAMERA_POSITION_WORLD, ALBEDO, ROUGHNESS, overhead);
	}
}
