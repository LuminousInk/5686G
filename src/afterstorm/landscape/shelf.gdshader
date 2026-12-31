shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_front, depth_draw_never;
#include "atmosphere.gdshaderinc"

uniform sampler2D vapour : filter_linear_mipmap, repeat_enable;
uniform vec4 event; // daylight, frontal passage, rainfall, flash
uniform vec2 travel; // integrated cloud motion in metres
uniform vec3 flash_origin = vec3(-.31, .46, -.84);
varying vec3 ray;

void vertex() {
	ray = VERTEX;
	POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * VERTEX, 1.);
	POSITION.z = POSITION.w * mix(CLIP_SPACE_FAR, 1., .00000045);
}

vec3 stars(vec3 d) {
	vec3 p = d * 165.;
	vec3 id = fract(floor(p) * vec3(.1475, .1653, .1379));
	id += dot(id, id.yzx + 17.31);
	float hash = fract((id.x + id.y) * id.z);
	float star = (1. - smoothstep(.03, .22, length(fract(p)-.5))) * step(.992, hash);
	vec3 sky = mix(vec3(.073, .064, .067), vec3(.008, .015, .037), smoothstep(.0, .64, d.y));
	sky += vec3(.65, .75, 1.) * star * smoothstep(.08, .37, d.y);
	vec3 moon = normalize(vec3(-.45,.42,-.78));
	float radius = length(d - moon);
	float light = exp(-22. * radius);
	float craters = texture(vapour, 17. * d.xy).r;
	sky += vec3(.13, .17, .27) * light;
	sky += vec3(1.7, 1.8, 1.9) * (.60 + .66 * craters) * (1. - smoothstep(.0105, .0128, radius));
	return sky;
}

float field(vec2 p) {
	return texture(vapour, p).r - .5;
}

vec3 storm_front(vec3 d, vec3 air, vec2 flow, float facing) {
	float high = max(d.y, .0);
	float day = event.x;
	float cloud = event.y;
	float rain = event.z;
	float flash = event.w;
	// Project the NNW windward side of the shelf onto a shallow layer.
	// Its apparent angular size grows as the leading edge approaches.
	vec2 bearing = normalize(vec2(-4., -12.));
	vec2 normal = vec2(bearing.y, -bearing.x);
	vec2 ground = d.xz / (high + .11);
	vec2 p = ground - flow;
	float forward = dot(d.xz, bearing);
	float side = dot(d.xz, normal);
	vec2 local = vec2(dot(p, normal), dot(p, bearing));
	vec2 shear = vec2(field(p * .047 + .63), field(p * .029 + .14));
	// The lower line is at a separate altitude. Shear at the lip rolls
	// the scud back toward the cool wake as the shelf approaches.
	vec2 bank = vec2(side * .40, high * .74) - flow * .12;
	float body = field(p * .148 + .040 * shear);
	float scallop = field(local * vec2(.30, .147) + .061 * shear - flow * .14);
	float scud = field(local * .65 + .081 * shear - flow * .16);
	float curl = field(bank + .031 * shear);
	float grain = field(bank * vec2(2.64, 3.53) + .082 * shear - flow * .45);
	float depth = smoothstep(.12, .92, cloud);
	float draw = smoothstep(.20, .49, cloud);
	float arc = forward + .34 * side * side + depth * (high + .57) - .75;
	float leading = (.065 + 1.61 * pow(cloud, 1.67)) * max(.0, forward);
	float distance_to_edge = leading + .65 * depth * depth + .31 * depth - high;
	distance_to_edge += .14 * body + .085 * scallop + .039 * scud;
	float overlap = smoothstep(-.089, .070, distance_to_edge) * smoothstep(-.32, .22, arc);
	overlap = mix(overlap, 1., smoothstep(.62, .86, cloud));
	// Roll bands align to the advancing front. Ground turbulence roughens
	// the windward lip. The upper shoulders are broad and swept smooth.
	float underside = .095 + .235 * depth + .094 * side - .043 * side * side;
	underside += .050 * curl + .046 * scallop + .027 * scud;
	float deck = smoothstep(-.046, .036, high - underside + .064 * grain);
	float tier = high - underside - .059 - .043 * depth;
	float ridge = tier + .033 * curl + .028 * scallop + .015 * scud;
	float lip = smoothstep(-.057, .012, ridge + .010 * grain) * (1. - smoothstep(.012, .077, ridge));
	float crown = ridge - .103 - .048 * depth - .018 * curl + .031 * side;
	float second = smoothstep(-.052, .011, crown) * (1. - smoothstep(.011, .10, crown));
	float core = exp(-abs(tier + .049 + .014 * grain) * 13.);
	// Sheared rain curtains overlap. Their low frequency tint varies with
	// light in the far sky, and the near drops belong to the rain volume.
	vec2 rain_path = d.xz * .46 - flow * .32 + vec2(.108, -.097) * high;
	float curtain = field(rain_path + vec2(.042, -.027) * curl);
	float density = clamp(.49 + .88 * body + .47 * scallop + .23 * scud, .08, .94);
	float sunward = field((p + sun.xz * .22) * .148 + shear * .040);
	float silver = .48 + (body - sunward) * .91 + .35 * grain;
	silver = clamp(silver + .24 * lip + .18 * second - .47 * core, .045, 1.);
	vec3 edge = mix(vec3(.36, .462, .65), vec3(.96, .764, .56), pow(facing, 1.86));
	vec3 canopy = mix(vec3(.022, .032, .065), edge, silver * (.66 - .47 * density));
	canopy *= 1. - .52 * rain;
	vec3 shaft = vec3(.164, .213, .293) * (.94 + .67 * curtain + .13 * curl);
	shaft += vec3(.44, .29, .15) * facing * facing * (.91 + .41 * curtain - .28 * rain);
	vec3 storm = mix(shaft, canopy, deck);
	float arch = draw * smoothstep(.05, .67, forward) * (1. - rain * .83);
	storm += edge * (.47 * lip + .24 * second) * arch;
	storm *= .10 + .90 * day;
	float virga = smoothstep(.19, .82, cloud) * (.16 + .86 * rain + .048 * curtain);
	float above_ground = smoothstep(-.061, -.004, d.y);
	float visible = overlap * above_ground * clamp(mix(virga, 1., deck), 0., 1.);
	vec3 color = mix(air, storm, visible * smoothstep(.089, .18, cloud));
	float in_cloud = max(dot(d, normalize(flash_origin)), .0);
	vec3 strike = vec3(.66, .76, 1.) * flash * (1. + body + scallop);
	color += strike * above_ground * (.28 + 2.7 * pow(in_cloud, 9.) + 8. * pow(in_cloud, 140.));
	return color;
}

void fragment() {
	vec3 d = normalize(ray);
	float day = event.x;
	float cloud = event.y;
	float flash = event.w;
	float facing = max(dot(d, sun), 0.);
	// A faster, ragged lower deck moves separately from the cirrus.
	vec2 flow = travel * .00074;
	vec2 high_flow = .042 * sin(travel * .0038);
	vec3 air = daylight_sky(d, high_flow, .0) * .92;
	float disc = 1. - smoothstep(.0038, .0058, length(d - sun));
	air += vec3(43., 35., 24.) * disc * (1. - smoothstep(.32, .81, cloud));
	if (day < 1.) {
		air = mix(stars(d), air, day * day);
	}
	vec3 color = air;
	if (cloud > .089 || flash > .0) {
		color = storm_front(d, air, flow, facing);
	}
	ALBEDO = color;
	ALPHA = 1.;
}
