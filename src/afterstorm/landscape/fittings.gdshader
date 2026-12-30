shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Alpha codes the treatment of the metalwork, including fluted lamp
// reflectors, surviving panes of dirty glass and the unpainted wire.
uniform sampler2D iron : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D surface : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D wash : repeat_enable, filter_linear_mipmap;
uniform vec4 sky_pulse;
uniform vec3 weather = vec3(1., 0., 0.);
varying vec3 p;
varying vec3 outward;
varying vec3 pigment;

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	outward = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	pigment = pow(COLOR.rgb, vec3(2.2));
	// Godot transforms this basis with each wagon and container instance.
	TANGENT = abs(NORMAL.y) > .9 ? vec3(1.,0.,0.) : normalize(cross(vec3(0.,1.,0.), NORMAL));
	BINORMAL = cross(NORMAL, TANGENT);
}

void fragment() {
	vec2 uv = abs(outward.y) > .8 ? p.xz : vec2(p.x + p.z, -p.y);
	vec3 oxide = texture(iron, uv * .71).rgb;
	vec3 cut = texture(wash, uv * vec2(.32, .07)).rgb;
	float spill = smoothstep(.54, .87, cut.r + .17 * cut.b);
	float wet = weather.y * clamp(.83 * outward.y + spill * .61 + .26, 0., 1.);
	float chipped = smoothstep(.68, .87, .54 * cut.g + .30 * cut.b + .18 * spill);
	vec3 base = mix(pigment * (.79 + .53 * oxide.r + .38 * cut.b), oxide, .62 * chipped);
	float emission = 0.;
	float metallic = .51;
	float polish = .61 + .13 * cut.b;
	float strength = .91;
	if (COLOR.a < .15) {
		// The lamp continues to emit during daylight.
		base = pigment;
		float slot = round(COLOR.a * 100.) - 1.;
		emission = 6.8 * smoothstep(.0, .39, 9. * weather.z - slot);
		metallic = .07;
		polish = .18;
	} else if (COLOR.a < .4) {
		metallic = .06;
		polish = .19 + .17 * spill;
		emission = .22 * weather.x;
		strength = .12;
	} else if (COLOR.a < .75) {
		metallic = .11;
		polish = .56;
		if (COLOR.a > .61) {
			// Pale enamel receives the unobstructed upper sky. The
			// original irradiance bake predates the lettering.
			emission = .29 * weather.x;
			strength = .22;
			base = mix(base, pigment, .72);
		}
	} else if (COLOR.a > .86 && COLOR.a < .96) {
		// A fresh strip of wheel wear runs along the crown of both rails.
		float rub = smoothstep(.002, .016, min(UV.x, .093 - UV.x)) * max(.0, outward.y);
		float stain = cut.g;
		base = mix(base, vec3(.52, .51, .47) * (.67 + .48 * stain), rub);
		polish = mix(polish, .21 + .09 * stain, rub);
		metallic = mix(metallic, .87, rub);
		strength = mix(strength, .12, rub);
	}
	ALBEDO = base * (1. - wet * .29);
	ROUGHNESS = mix(polish, .13, wet);
	METALLIC = metallic;
	NORMAL_MAP = texture(surface, uv * .71).rgb;
	NORMAL_MAP_DEPTH = strength;
	EMISSION = base * (emission + .057 * weather.x);
	if (sky_pulse.w > .0) {
		float lobe = .24 + .81 * max(.0, dot(outward, normalize(sky_pulse.xyz - p)));
		EMISSION += base * vec3(.64, .80, 1.) * sky_pulse.w * lobe;
	}
}
