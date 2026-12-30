shader_type spatial;
render_mode diffuse_burley;
// The Horde's skin and work clothes. The model's own maps give the form; this adds what a life at the furnaces leaves on it:
// cracked hide, soot in the folds, sweat over the high places, burns, and the road up to the knees.
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D form : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D crack_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D crack_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform bool cloth = false;
uniform float own = 0.0;
// Where this bit of skin sits on the standing body, in metres. It stays put however the body moves.
varying vec3 spot;
varying vec3 lean;

void vertex() {
	spot = CUSTOM0.xyz;
	lean = CUSTOM1.xyz;
}

float hash(vec3 v) {
	v = fract(v * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yxz + 33.33);
	return fract((v.x + v.y) * v.z);
}

float cloud(vec3 v) {
	vec3 q = floor(v);
	vec3 u = smoothstep(vec3(0.0), vec3(1.0), fract(v));
	return mix(mix(mix(hash(q), hash(q + vec3(1, 0, 0)), u.x), mix(hash(q + vec3(0, 1, 0)), hash(q + vec3(1, 1, 0)), u.x), u.y),
		mix(mix(hash(q + vec3(0, 0, 1)), hash(q + vec3(1, 0, 1)), u.x), mix(hash(q + vec3(0, 1, 1)), hash(q + 1.0), u.x), u.y), u.z);
}

float drift(vec3 v) {
	return cloud(v) * 0.55 + cloud(v * 2.3 + 7.3) * 0.3 + cloud(v * 5.1 + 19.0) * 0.15;
}

vec4 wrapped(sampler2D map, float size, vec3 share) {
	return texture(map, spot.zy / size) * share.x + texture(map, spot.xz / size) * share.y + texture(map, spot.xy / size) * share.z;
}

void fragment() {
	vec3 share = pow(abs(normalize(lean)), vec3(5.0));
	share /= share.x + share.y + share.z;
	vec3 base = texture(skin, UV).rgb;
	vec3 lump = texture(form, UV).xyz * 2.0 - 1.0;
	lump.z = sqrt(max(0.0, 1.0 - dot(lump.xy, lump.xy)));
	float near = 1.0 - smoothstep(8.0, 24.0, -VERTEX.z);
	vec3 pore = wrapped(crack_n, cloth ? 0.55 : 0.34, share).xyz * 2.0 - 1.0;
	float pit = dot(wrapped(crack_c, cloth ? 0.55 : 0.34, share).rgb, vec3(0.333));
	vec3 mine = spot + own * 31.0;
	float broad = drift(mine * 2.6);
	float small = drift(mine * 11.0);
	// Folds: where the sculpt leans away hard, dirt never comes out.
	float fold = smoothstep(0.12, 0.60, length(lump.xy));
	vec3 ink;
	float rough;
	if (cloth) {
		// Canvas that was brown once: bleached on top, black with oil where hands get wiped.
		ink = mix(vec3(0.040, 0.031, 0.022), vec3(0.085, 0.066, 0.044), smoothstep(0.35, 0.65, broad));
		// Threads, close to.
		vec2 thread = abs(fract(vec2(spot.x + spot.z, spot.y) * 170.0) - 0.5);
		ink *= mix(1.0, 0.70 + 1.2 * thread.x * thread.y * 4.0, 1.0 - smoothstep(1.5, 5.0, -VERTEX.z));
		ink *= mix(1.0, 0.32, smoothstep(0.56, 0.68, drift(mine * 3.7 + 41.0)));
		ink = mix(ink, vec3(0.115, 0.085, 0.052), smoothstep(0.52, 0.72, small) * 0.4);
		ink *= 1.0 - 0.45 * fold;
		rough = 0.93;
		NORMAL_MAP = normalize(vec3(lump.xy * 1.5 + pore.xy * 0.22 * near, lump.z)) * 0.5 + 0.5;
	} else {
		float grey = dot(base, vec3(0.2126, 0.7152, 0.0722));
		ink = mix(vec3(grey), base, 0.86) * tint;
		ink *= 0.66 + 0.60 * smoothstep(0.30, 0.68, broad);
		// Blood close under the skin, then the cracks in it.
		ink = mix(ink, ink * vec3(1.35, 0.78, 0.62), smoothstep(0.50, 0.70, drift(mine * 4.3 + 23.0)) * 0.6);
		ink *= mix(1.0, 0.42 + 1.55 * pit, near * 0.85);
		// Soot in the folds, and in drifts over the shoulders and arms.
		float soot = clamp(fold * 0.70 + smoothstep(0.52, 0.70, small * 0.45 + broad * 0.55) * 0.62, 0.0, 0.85);
		ink = mix(ink, vec3(0.026, 0.023, 0.020), soot);
		float burn = smoothstep(0.62, 0.72, drift(mine * 7.0 + 71.0)) * (0.4 + 0.6 * pit);
		ink = mix(ink, vec3(0.135, 0.060, 0.042), burn * 0.55);
		// Sweat over whatever the dirt has left bare.
		rough = mix(0.42, 0.86, clamp(soot + small * 0.6, 0.0, 1.0)) + 0.16 * (0.5 - pit) * near;
		NORMAL_MAP = normalize(vec3(lump.xy * 1.6 + pore.xy * 0.75 * near, lump.z)) * 0.5 + 0.5;
	}
	// The road, up to the knee and thickest at the foot.
	float road = smoothstep(0.62, 0.0, spot.y + (small - 0.5) * 0.6);
	ink = mix(ink, vec3(0.125, 0.082, 0.045) * (0.6 + 0.8 * pit), road * 0.7);
	rough = mix(rough, 0.97, road);
	ALBEDO = ink;
	ROUGHNESS = clamp(rough, 0.2, 1.0);
	SPECULAR = cloth ? 0.2 : 0.45;
	NORMAL_MAP_DEPTH = 1.0;
}
