shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "shelter.gdshaderinc"

uniform sampler2D iron : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D surface : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wash : repeat_enable, filter_linear_mipmap;
uniform sampler2D stencil : repeat_disable, filter_linear_mipmap;
uniform vec2 weather = vec2(1.,0.);
varying vec3 point;
varying vec3 outward;
varying vec3 local;
varying vec3 marks;

void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	outward = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	local = VERTEX - vec3(0.,2.14,0.);
	marks = INSTANCE_CUSTOM.rgb;
	// A water car and a fuel car share the same pressure vessel.
	float end = step(2.899,abs(local.x));
	float facing = sign(local.x);
	vec3 ref = end > .5 ? vec3(0.,0.,-facing) : vec3(1.,0.,0.);
	if (abs(dot(ref,NORMAL)) > .94) { ref = vec3(1.,0.,0.); }
	TANGENT = normalize(ref - NORMAL * dot(ref,NORMAL));
	BINORMAL = cross(NORMAL,TANGENT);
}

float ink(vec2 at, float row, float pitch) {
	vec2 grid = vec2(at.x,-at.y) / pitch;
	vec2 st = (vec2(32.,4.5+9.*row) + grid) / vec2(64.,128.);
	float paint = texture(stencil,st).r;
	return paint * (1. - smoothstep(3.15,4.05,abs(grid.y)));
}

void fragment() {
	float oil = marks.x;
	float seed = marks.y;
	float serial = 2. + 6. * oil + round(5. * marks.z);
	float x = abs(local.x);
	float age = .68 + .45 * seed + .16 * abs(marks.z - .5);
	float end = smoothstep(2.844,2.899,x);
	vec2 head = vec2(-sign(local.x) * local.z,local.y);
	float label_face = step(2.911,x);
	vec2 panel = mix(vec2(local.x * sign(local.z) - .98,local.y),head,label_face);
	vec2 face = mix(vec2(local.x,local.y),head,end);
	vec2 map = face + vec2(seed * 3.1,seed);
	vec2 st = (map - vec2(.0,(1. - end) * .66 * local.z)) * .74;
	vec3 bars = texture(wash,map * vec2(.283,.046)).rgb;
	vec3 grit = texture(wash, st * .82).rgb;
	vec3 oxide = texture(iron, st).rgb;
	float weld = 1. - smoothstep(.005,.021,abs(x - 2.815));
	float girth = 1. - smoothstep(.062,.078,abs(x - 1.79));
	float runoff = smoothstep(.54,.82,.65 * bars.r + .31 * bars.b + .21 * grit.b);
	float bottom = 1. - smoothstep(-1.,-.27,local.y);
	float grime = clamp(.46 * runoff + .55 * bottom + .35 * girth + .21 * weld,0.,1.);
	float runoff_seed = smoothstep(.35,.80,.62 * grit.b + .68 * bars.g);
	float rings = 1. - smoothstep(.091,.24,abs(x - 1.79));
	float ring_stain = rings * (1. - smoothstep(.17,.98,local.y)) * runoff_seed;
	float scratch = smoothstep(.708,.85,.41 * grit.g + .34 * bars.g + .12 * runoff + .22 * grit.b + .05 * bottom);
	grime = min(1., grime + .52 * ring_stain + .17 * (1. - end) * (1. - smoothstep(.23,.75,x)));
	vec3 steel = vec3(.124,.107,.087) * (.58 + .77 * grit.b);
	vec3 shell = mix(vec3(.53,.481,.385),vec3(.043,.042,.044),oil);
	vec3 stripe = mix(vec3(.026,.132,.148),vec3(.59,.25,.055),oil);
	float belt = 1. - smoothstep(.146,.154,abs(local.y + .145));
	shell = mix(shell,stripe,belt);
	shell = mix(shell,steel,.83 * max(weld,girth));
	vec2 sign_at = panel - vec2(.0,.227);
	// Flammable cargo placards sit above the stamped load.
	float horizontal = mix(local.x * sign(local.z) + 1.115,head.x,label_face);
	float label = abs(horizontal) + abs(local.y - .634) + .026 * grit.b;
	float badge = (1. - smoothstep(.193,.204,label)) * oil;
	float edge = smoothstep(.130,.136,label) - smoothstep(.146,.156,label);
	shell = mix(shell,mix(vec3(.38,.057,.029),vec3(.68,.62,.54),edge),badge);
	float cargo = ink(sign_at,oil,mix(.028,.031,label_face));
	float id = ink(panel + vec2(.0,.145),serial,.023);
	float show = max(label_face,(1. - smoothstep(1.64,1.79,x)) * smoothstep(.72,.94,abs(local.z)));
	shell = mix(shell,mix(vec3(.023,.033,.034),vec3(.67,.54,.32),oil),show * cargo);
	shell = mix(shell,mix(vec3(.85,.76,.61),vec3(.034,.028,.026),oil),show * id);
	// Recessed seam, saddle shadow, runoff from the cap and patchy primer.
	float saddle = (1. - end) * (1. - smoothstep(.62,.94,x)) * smoothstep(.34,.99,local.y);
	float wear = clamp(.72 * scratch + .41 * grime * grit.b + .38 * ring_stain,.0,.95);
	wear = min(1.,wear * age);
	float wet = weather.y * clamp(.71 + .65 * outward.y + .36 * runoff,.0,1.);
	vec3 coat = mix(shell * (.78 + .43 * grit.r),oxide,wear);
	coat *= (1. - .50 * grime) * (1. - .46 * saddle) * (1. - .18 * wet);
	ALBEDO = coat;
	AO = clamp(1. - .5 * bottom - .6 * saddle,.27,1.);
	METALLIC = clamp(.08 + .62 * girth + .34 * wear,.04,.79);
	ROUGHNESS = mix(.49 + .27 * wear + .16 * grit.b,.16 + .12 * wear,wet);
	NORMAL_MAP = texture(surface,st).rgb;
	NORMAL_MAP_DEPTH = .31 + .61 * wear;
	EMISSION = coat * weather.x * vec3(.126,.092,.067) * AO;
	if (sky_pulse.w > .0) {
		EMISSION += storm_bounce(point,outward,CAMERA_POSITION_WORLD,coat,ROUGHNESS,1.);
	}
}
