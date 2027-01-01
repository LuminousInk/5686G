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
// Set by weather/weather.gd: settled dust, wind strength, wind heading.
global uniform vec4 storm;
// Sun on one side, damp on the other, and what the last storm left. 0 turns it off.
uniform float weathering : hint_range(0.0, 1.0) = 1.0;
// South and a little west, where the Texas sun does its harm.
const vec3 SUNWARD = vec3(-.40, .42, .81);
varying flat float kind;
varying flat float own;
varying vec3 spot;
varying vec3 up;
// Size in metres of the flat face this is on, 0 where the part is round.
varying flat vec2 rim;
// Paint knocked off corners, and grime left in the hollows. 0 turns both off.
uniform float edge_wear : hint_range(0.0, 1.0) = 1.0;
varying vec3 facing;

void vertex() {
	kind = UV2.x;
	own = UV2.y;
	spot = VERTEX;
	up = NORMAL;
	rim = CUSTOM0.xy;
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec3 along = abs(NORMAL.y) > .9 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL));
	TANGENT = along;
	BINORMAL = cross(NORMAL, along);
}

float grey(vec3 c) { return dot(c, vec3(.33)); }

// 1 on a corner, 0 a few centimetres in, broken up by whatever grain the surface has.
float knocked(vec2 uv, float grain) {
	vec2 in_from = min(uv, rim - uv);
	float off = min(in_from.x, in_from.y);
	float band = min(.055, min(rim.x, rim.y) * .16);
	// Once the band is thinner than a pixel it would only shimmer.
	float seen = clamp(band / (fwidth(off) * 1.5 + 1e-5), 0.0, 1.0);
	return band > .0015 ? (1.0 - smoothstep(.15, 1.0, off / band + (grain - .5) * 1.5)) * seen * edge_wear : 0.0;
}

// How well loose dust holds on each finish: it slides off enamel and zinc and
// stays in cloth, rough brick and bare wood. Lamps, leaves and water keep none.
float holds_dust(float finish) {
	if (finish < .5) return .55;
	if (finish < 1.5) return .75;
	if (finish < 2.5) return .85;
	if (finish < 4.5) return 1.0;
	if (finish < 5.5) return 1.1;
	if (finish < 6.5) return .8;
	if (finish < 7.5) return 0.0;
	if (finish < 8.5) return .45;
	if (finish < 9.5) return .9;
	return finish < 10.5 ? .5 : 0.0;
}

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
		float worn = sheet ? 0.0 : knocked(UV, mix(run, cloud, .5) + (g - .5) * .5);
		float wear = oxide * .55 + run * .65 + cloud * .35 + (own - .5) * .30 + worn * .42;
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
			// The very lip is rubbed to bare steel.
			float bare = smoothstep(.72, 1.0, worn) * (1.0 - oxide * .6);
			ink = mix(ink, vec3(.30, .285, .265) * (.7 + g * .6), bare * .75);
			rough = mix(rough, .46, bare);
			metal = mix(metal, .65, bare);
		} else {
			ink = ink * (.45 + g * 1.05);
			rough = orm.g;
			metal = orm.b;
			depth = .14;
			// Handled iron polishes on its corners and keeps its scale in the pits.
			ink *= 1.0 + worn * .55;
			rough = mix(rough, .42, worn * .7);
		}
	} else if (kind < 2.5) {
		float grain = grey(texture(iron_c, at * vec2(.05, 1.6)).rgb);
		float knot = grey(texture(stone_c, at * vec2(.22, .9)).rgb);
		ink *= .42 + grain * .85 + (knot - .5) * .5;
		n = texture(stone_n, at * vec2(.2, 1.2)).rgb;
		rough = .9;
		// Splintered corners show paler wood than the weathered face.
		float split = knocked(UV, grain * .7 + knot * .3);
		ink = mix(ink, vec3(grey(ink)) * vec3(1.50, 1.33, 1.08) + .018, split * .7);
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
		// Knocked corners show the raw middle of the brick. Dirt stays in the joints.
		ink *= mix(1.0, .55 + .45 * orm.r, edge_wear);
		ink = mix(ink, ink * 1.35 + vec3(.045, .022, .014), knocked(UV, cloud) * .8);
	} else if (kind < 4.5) {
		vec3 c = texture(stone_c, at * .4).rgb;
		ink *= .55 + grey(c) * .85;
		n = texture(stone_n, at * .4).rgb;
		vec3 orm = texture(stone_orm, at * .4).rgb;
		occlusion = orm.r;
		rough = mix(.93, orm.g, .65);
		ink *= mix(1.0, .55 + .45 * orm.r, edge_wear);
		ink = mix(ink, ink * 1.28 + .035, knocked(UV, grey(c)) * .8);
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
	if (weathering > 0.0) {
		// Two hundred summers from one side. Each finish takes them its own way.
		float sun = smoothstep(.05, .95, dot(facing, SUNWARD)) * weathering;
		float lee = smoothstep(.10, .85, -facing.z) * weathering;
		if (kind < .5) {
			// Enamel chalks: paler, flatter, no shine left.
			ink = mix(ink, vec3(grey(ink)) * 1.18 + .025, sun * (.16 + .22 * cloud) * (1.0 - metal));
			rough = mix(rough, .93, sun * .55 * (1.0 - metal));
		} else if (kind < 1.5) {
			// Bare iron goes from orange to a dark brown scale out of the sun.
			ink *= mix(vec3(1.0), vec3(.70, .62, .58), lee * (.35 + .4 * run));
		} else if (kind < 2.5) {
			// Boards silver in the sun and go green-black where they stay damp.
			ink = mix(ink, vec3(grey(ink)) * vec3(1.20, 1.17, 1.12) + .012, sun * .55);
			ink *= mix(vec3(1.0), vec3(.66, .71, .62), lee * (.3 + .5 * run));
		} else if (kind < 4.5 || (kind > 8.5 && kind < 9.5)) {
			// Masonry holds water low on the side that never dries.
			float damp = lee * (1.0 - smoothstep(.2, 2.6, spot.y + (cloud - .5) * 2.2));
			ink *= mix(vec3(1.0), vec3(.60, .64, .56), damp * .75);
		} else if (kind < 5.5) {
			ink = mix(ink, vec3(grey(ink)) * 1.15 + .02, sun * .45);
		}
	}
	if (kind < 6.5 || kind > 7.5) {
		// Dust settles on what faces up and splashes the foot of every wall.
		float foot = (1.0 - smoothstep(.0, .75, spot.y)) * .55;
		float lie = smoothstep(.55, .98, up.y) * .5;
		float dust = clamp(max(foot, kind > 10.5 ? 0.0 : lie) * (.35 + cloud), 0.0, .7);
		// A storm lays more on top, and plasters the walls it blew against.
		float struck = max(dot(facing.xz, -storm.zw), 0.0) * .55;
		float laid = storm.x * (max(facing.y, 0.0) * .9 + struck + .08) * (.35 + cloud) * holds_dust(kind) * weathering;
		dust = clamp(max(dust, 0.0) + laid * (1.0 - dust), 0.0, .88);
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
