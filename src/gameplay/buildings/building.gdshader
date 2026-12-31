shader_type spatial;
render_mode cull_disabled;
// Paints every solid part of a plot building. UV is in metres with U along the grain, UV2 holds the finish and a number of the part's own.
uniform sampler2D iron_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D iron_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D iron_orm : filter_linear_mipmap, repeat_enable;
uniform sampler2D brick_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool photo_brick = false;
uniform sampler2D brick_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brick_orm : filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_orm : filter_linear_mipmap, repeat_enable;
// How badly it has been hit, 0 to 1, and how high the crew has got with it.
instance uniform float harm = 0.0;
instance uniform float grown = 1000.0;
varying flat float kind;
varying flat float own;
varying vec3 spot;
varying vec3 up;

void vertex() {
	kind = UV2.x;
	own = UV2.y;
	spot = VERTEX;
	up = NORMAL;
	vec3 along = abs(NORMAL.y) > .9 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL));
	TANGENT = along;
	BINORMAL = cross(NORMAL, along);
}

float grey(vec3 c) { return dot(c, vec3(.33)); }

void fragment() {
	vec3 ink = COLOR.rgb;
	vec2 at = UV + own * vec2(7.3, 3.1);
	bool sheet = kind > 9.5 && kind < 10.5;
	// Broad stains shared by neighbouring parts, and streaks that run down walls.
	float cloud = grey(texture(stone_c, spot.xz * .11 + spot.y * .07).rgb);
	float run = grey(texture(iron_c, vec2((spot.x + spot.z) * .55, spot.y * .06)).rgb);
	if (spot.y > grown) {
		discard;
	}
	if (harm > .02) {
		// Loose sheets and boards go first, then holes are burnt through the thin stuff.
		bool thin = sheet || kind < .5 || (kind > 1.5 && kind < 2.5);
		float burn = grey(texture(stone_c, vec2(spot.x + spot.z * .6, spot.y + spot.z * .4) * .23).rgb);
		if ((sheet && own < harm * .3) || (thin && spot.y > .6 && burn < harm * .18)) {
			discard;
		}
	}
	vec3 n = vec3(.5, .5, 1.0);
	float depth = .8;
	float rough = .85;
	float metal = 0.0;
	float occlusion = 1.0;
	if (kind < 1.5 || sheet) {
		// Sheet UV.x runs along each rib. The iron bake crosses 16 ribs
		// along texture X, at the kit's nominal 16 cm pitch.
		vec2 uv = sheet ? vec2((UV.y / .16 + floor(own * 16.0)) / 16.0, -at.x * .18) : at * .45;
		float g = grey(texture(iron_c, uv).rgb);
		n = texture(iron_n, uv).rgb;
		vec3 orm = texture(iron_orm, uv).rgb;
		occlusion = orm.r;
		// The iron bake packs metallic as .78 minus .68 times the rust mask.
		// Keep exposed patches registered to that mask even in dark paint.
		float oxide = clamp((.78 - orm.b) / .68, 0.0, 1.0);
		float wear = oxide * .55 + run * .65 + cloud * .35 + (own - .5) * .30;
		if (sheet) {
			// Zinc weathers sooner than the enamel on the same structure.
			float spread = smoothstep(.52, .84, wear);
			ink = mix(ink * (.62 + g * .5), vec3(.23, .105, .05) * (.55 + g), spread);
			rough = mix(.38 + .16 * orm.g, max(.84, orm.g), spread);
			metal = mix(.55, .05, spread);
			depth = .38;
		} else if (kind < .5) {
			float chip = smoothstep(.70, .92, wear);
			// Sun takes the colour out of paint before the rust gets to it.
			ink = mix(ink, vec3(grey(ink)) * 1.1 + .02, .12 + .3 * cloud) * (.7 + .5 * cloud);
			ink = mix(ink * (.72 + g * .55), vec3(.17, .075, .035) * (.6 + g), chip * .85);
			rough = mix(.48 + .12 * orm.g, max(.88, orm.g), chip);
			// Enamel fills in the fine relief on signs and painted trim.
			occlusion = mix(1.0, orm.r, .35);
			depth = .065 + .07 * chip;
		} else {
			ink = ink * (.45 + g * 1.05);
			rough = orm.g;
			metal = orm.b;
			depth = .14;
		}
	} else if (kind < 2.5) {
		float grain = grey(texture(iron_c, at * vec2(.05, 1.6)).rgb);
		float knot = grey(texture(stone_c, at * vec2(.22, .9)).rgb);
		ink *= .42 + grain * .85 + (knot - .5) * .5;
		n = texture(stone_n, at * vec2(.2, 1.2)).rgb;
		rough = .9;
	} else if (kind < 3.5) {
		vec2 wall = vec2(spot.x + spot.z, -spot.y) * (photo_brick ? .333 : .55);
		vec3 c = texture(brick_c, wall).rgb;
		if (photo_brick) {
			// The photograph has its own colour; keep only how far this block strays from the usual ink.
			ink = c * ink / vec3(.434, .162, .102) * (.75 + .5 * cloud);
		} else {
			ink *= mix(c, vec3(grey(c)), .45) * (1.15 + .9 * cloud);
		}
		n = texture(brick_n, wall).rgb;
		vec3 orm = texture(brick_orm, wall).rgb;
		occlusion = orm.r;
		rough = mix(.92, orm.g, .7);
	} else if (kind < 4.5) {
		vec3 c = texture(stone_c, at * .4).rgb;
		ink *= .55 + grey(c) * .85;
		n = texture(stone_n, at * .4).rgb;
		vec3 orm = texture(stone_orm, at * .4).rgb;
		occlusion = orm.r;
		rough = mix(.93, orm.g, .65);
	} else if (kind < 5.5) {
		float weave = grey(texture(stone_c, at * .7).rgb);
		ink *= .78 + weave * .35 + (run - .4) * .35;
		n = texture(stone_n, at * .25).rgb;
		depth = .5;
		rough = .96;
		BACKLIGHT = ink * .35;
	} else if (kind < 6.5) {
		ink *= .7 + grey(texture(iron_c, at * .8).rgb) * .7;
		n = texture(stone_n, at * .8).rgb;
		rough = .95;
	} else if (kind < 7.5) {
		EMISSION = ink * 2.4;
		ink *= .4;
		rough = .5;
	} else if (kind < 8.5) {
		ink *= .7 + grey(texture(stone_c, at * 1.6).rgb) * .7;
		BACKLIGHT = ink * .6;
		rough = .8;
	} else if (kind < 9.5) {
		float c = grey(texture(stone_c, spot.xz * .3 + spot.yy * vec2(.3, .21)).rgb);
		ink *= .68 + c * .6;
		n = texture(stone_n, at * .3).rgb;
		rough = .95;
		depth = .6;
	} else {
		n = texture(stone_n, spot.xz * .25 + TIME * .012).rgb;
		depth = .25;
		rough = .06;
	}
	if (kind < 6.5 || kind > 7.5) {
		// Dust settles on what faces up and splashes the foot of every wall.
		float foot = (1.0 - smoothstep(.0, .75, spot.y)) * .55;
		float lie = smoothstep(.55, .98, up.y) * .5;
		float dust = clamp(max(foot, kind > 10.5 ? 0.0 : lie) * (.35 + cloud), 0.0, .7);
		ink = mix(ink, vec3(.50, .36, .22), dust);
		metal *= 1.0 - dust;
		rough = mix(rough, .95, dust);
	}
	if (harm > .02) {
		float soot = grey(texture(stone_c, vec2(spot.x - spot.z, spot.y * .5) * .13 + .37).rgb);
		float black = smoothstep(.85 - harm * .75, 1.0 - harm * .55, 1.0 - soot + harm * .15);
		ink *= 1.0 - black * .82;
		EMISSION *= 1.0 - black;
		rough = mix(rough, .97, black);
	}
	ALBEDO = ink;
	AO = occlusion;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = .4;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = depth;
}
