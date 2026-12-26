shader_type spatial;

uniform vec4 pigment : source_color;
uniform float finish;
uniform float metal;
uniform bool masonry;
varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float noise2(vec2 p) {
	vec2 a = floor(p);
	vec2 w = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(a), hash(a+vec2(1,0)), w.x),
		mix(hash(a+vec2(0,1)), hash(a+vec2(1,1)), w.x), w.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 n = abs(world_normal);
	vec2 p = n.y > 0.7 ? world_pos.xz : vec2(n.x > n.z ? world_pos.z : world_pos.x, world_pos.y);
	float stains = noise2(p*1.3)*0.5 + noise2(p*5.2)*0.3 + noise2(p*21.0)*0.2;
	float grain = noise2(p*74.0) - 0.5;
	vec3 base = pigment.rgb * (0.43 + 0.9*stains + 0.26*grain);
	if (masonry) {
		vec2 cell = p / vec2(0.39,0.145);
		cell.x += mod(floor(cell.y),2.0)*0.5;
		vec2 border = min(fract(cell),1.0-fract(cell))*vec2(0.39,0.145);
		float mortar = 1.0-smoothstep(0.003,0.009,min(border.x,border.y));
		base *= 0.75 + hash(floor(cell))*0.55;
		base = mix(base,vec3(0.18,0.145,0.105),mortar*0.62);
	}
	ALBEDO = base;
	METALLIC = metal;
	ROUGHNESS = clamp(finish+0.27*(stains-0.5)+0.08*grain,0.1,1.0);
}
