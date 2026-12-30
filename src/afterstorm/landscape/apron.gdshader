shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "shelter.gdshaderinc"
#include "../weather/trace.gdshaderinc"
uniform sampler2D slab : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D slab_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D wash : filter_linear_mipmap, repeat_enable;
uniform sampler2D irradiance : filter_linear, repeat_disable;
uniform vec3 weather = vec3(0., 0., 3.6); // pore saturation, rain rate, indirect light
uniform bool pit;
uniform bool oil;
varying vec3 point;

void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	TANGENT = vec3(1., 0., 0.);
	BINORMAL = vec3(0., 0., 1.);
}

vec2 drop(vec2 p, float phase) {
	vec2 cell = floor(p);
	vec3 h = fract(vec3(cell.xyx) * vec3(.1031, .11369, .13787));
	h += dot(h, h.yxz + 19.19);
	h = fract((h.xxy + h.yzz) * h.zyx);
	vec2 delta = fract(p) - .5 - (h.xy - .5) * .48;
	float age = fract(phase + h.z);
	float radius = length(delta);
	float wave = radius - age * .265;
	float damp = (1. - age) * smoothstep(.0, .08, age);
	return delta / max(.01, radius) * sin(133. * wave) * exp(-39. * abs(wave)) * damp;
}

void fragment() {
	vec2 p = point.xz;
	float r = length(p);
	float range = distance(CAMERA_POSITION_WORLD, point);
	float near_lens = 1. - smoothstep(5., 17., range);
	float sky = exposure_at(point, drift);
	// Wind moves the rain shadow. Painted concrete stays fixed to the site.
	float overhead = dot(drift, drift) > .0 ? exposure_at(point, vec2(0.)) : sky;
	float damp = weather.x * sky;
	// Cracked pad with a hard-working inner ring, coarse shoulder and dusty
	// wind deposits. The larger field determines where the pad shows through.
	vec3 field = texture(wash, p * vec2(.014, .019)).rgb;
	vec3 grit = texture(wash, p * .139 + field.r * .017).rgb;
	vec2 joint = abs(fract((p + vec2(.71, .24)) / 4.2) - .5) * 4.2;
	float cut = 1. - smoothstep(.003, .010 + range * .0007, min(joint.x, joint.y));
	cut *= .36 + .64 * grit.b;
	float paving = 1. - smoothstep(9.15, 14.7, r + 2. * field.r);
	paving = max(paving, 1. - overhead);
	float loose = smoothstep(.39, .67, .79 * field.r + .26 * grit.r + .09 * grit.b - .32 * paving);
	if (pit) { loose = 0.; }
	vec2 st = p / 4.2;
	vec2 uv = mat2(vec2(.96, .28), vec2(-.28, .96)) * p * .29;
	vec3 rock = texture(soil, uv).rgb;
	vec3 stone = texture(slab, st).rgb * vec3(2.55, 2.95, 3.8);
	vec2 rock_n = texture(soil_normal, uv).rg - .5;
	rock_n = mat2(vec2(.96, -.28), vec2(.28, .96)) * rock_n;
	vec2 normal = texture(slab_normal, st).rg - .5;
	vec2 rock_arm = texture(soil_arm, uv).rg;
	vec3 base = mix(stone, rock * vec3(.78, .89, 1.02), loose);
	float macro = clamp(.56 + .48 * field.r + .37 * grit.r + .13 * (grit.b - .5), .46, 1.26);
	base *= macro;
	float cracks = (1. - smoothstep(.06, .55, grit.g)) * (.30 + .7 * (1. - field.r));
	float grooves = mix(max(cut * .77, cracks * .45), cracks * .24, loose);
	base *= 1. - grooves;
	float rough = mix(.69 + .14 * grit.b, rock_arm.g, loose);
	float ao = mix(1. - .55 * grooves, .42 + .58 * rock_arm.r, loose);
	normal = mix(2.3 * normal, rock_n * .71, loose);
	float metal = 0.;
	float depth = .53 * (1. - field.r) + .25 * (1. - grit.r) + .18 * (1. - grit.g) + .09 * grooves;
	float wet = clamp(damp * (.66 + .83 * depth), 0., 1.);
	if (pit) {
		// Long iron oxide smears, a scored steel track and a dark concrete bed.
		float trail = texture(wash, p * vec2(.25, .018) + .4).r;
		float groove = 1. - smoothstep(.009, .034, abs(fract((r + .005 * grit.b) * 1.4) - .5));
		base *= vec3(.45, .49, .54) * (1. - .32 * groove) * (.55 + .5 * trail);
		base = mix(base, vec3(.099, .040, .014), .48 * smoothstep(.57, .89, trail));
		wet = max(wet, smoothstep(.18, .60, depth));
		depth += .29 + .12 * trail;
		rough *= .77;
	} else {
		// Chipped perimeter paint and short tram marks define the live bridge.
		float a = atan(p.y, p.x);
		float band = 1. - smoothstep(.067, .087, abs(r - 8.29));
		float dash = step(.23, fract(48. * a / TAU)) * (1. - smoothstep(.013, .027, abs(r - 8.51)));
		float track = smoothstep(.014, .045, abs(r - 8.11));
		float paint = max(band, dash) * smoothstep(.23, .55, .74 * grit.b + .28 * grit.g - grooves);
		base = mix(base, vec3(.77, .39, .026) * (.65 + .5 * field.r), paint);
		base *= .77 + .23 * track;
	}
	float fill = smoothstep(.74, .87, depth + wet * .47 - loose * .27);
	if (oil) {
		// Thin hydrocarbon film changes hue with the angle to the eye.
		float incidence = dot(VIEW, NORMAL);
		vec3 stain = .5 + .5 * cos(incidence * 23. + 13. * field.r + 9. * grit.r + vec3(0., 2., 4.));
		base *= vec3(.39, .41, .45) + .12 * stain;
		metal = .10 + .11 * grit.b;
		fill = .95;
	}
	base *= 1. - (.27 + .14 * loose) * wet;
	rough = mix(rough, .27 + .13 * grit.b, wet);
	rough = mix(rough, .075 + .068 * field.r + .047 * weather.y, fill);
	normal *= 1. - .966 * fill;
	if (weather.y > .001 && fill > .02 && range < 17.) {
		vec2 ripples = drop(p * 2.6, TIME * 1.67) + drop(p.yx * 3.8 + .51, TIME * 1.92).yx;
		normal += ripples * (.055 * weather.y * sky * near_lens * fill);
	}
	if (range < 15. && tread_time.x>=0.) {
		float mark=tread(p)*(1.-smoothstep(7.,15.,range))*(1.-.82*fill);
		// Water in the lugs darkens dry pores. A squeeze of water
		// temporarily breaks the smooth specular film in the pit.
		base*=1.-mark*(.44+.2*loose);
		rough=mix(rough,mix(.19,.48,wet),mark);
		normal*=1.-.45*mark;
	}
	if (tread_time.y>0. && fill>.038 && range<13.) {
		normal+=interference(p)*(.26*near_lens*fill);
	}
	ALBEDO = base;
	ROUGHNESS = clamp(rough, .071, 1.);
	METALLIC = metal;
	SPECULAR = mix(.36, .29, fill);
	AO = ao;
	NORMAL_MAP = vec3(normal + .5, 1.);
	EMISSION = texture(irradiance, UV2).rgb * base * weather.z * ao * (1. - .68 * metal);
	EMISSION += storm_bounce(point, vec3(0., 1., 0.), CAMERA_POSITION_WORLD, ALBEDO, ROUGHNESS, overhead);
}
