shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

// One quad stretched between the tail and head of a round and turned to the eye.
// It never gets thinner than a few pixels, so a distant round stays a streak.
uniform vec3 tail;
uniform vec3 head;
uniform vec3 tint : source_color = vec3(1.0, 0.7, 0.35);
uniform float wide = 0.035;

void vertex() {
	vec3 a = (VIEW_MATRIX * vec4(tail, 1.0)).xyz;
	vec3 b = (VIEW_MATRIX * vec4(head, 1.0)).xyz;
	// Keep both ends in front of the eye.
	float near = -0.05;
	if (a.z > near && b.z < near) { a = mix(a, b, (near - a.z) / (b.z - a.z)); }
	if (b.z > near && a.z < near) { b = mix(b, a, (near - b.z) / (a.z - b.z)); }
	vec3 at = mix(a, b, UV.y);
	vec3 side = cross(b - a, at);
	side = length(side) > 0.00001 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	float pixel = -at.z * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	VERTEX = at + side * (UV.x - 0.5) * max(wide, pixel * 6.0);
}

void fragment() {
	float off = abs(UV.x - 0.5) * 2.0;
	float core = smoothstep(0.45, 0.1, off);
	float halo = pow(1.0 - off, 2.2);
	// Hot at the head, dying along the tail.
	float along = pow(UV.y, 1.7);
	// Blended rather than added: added light vanishes against sunlit sand.
	ALBEDO = mix(tint * tint * 2.4, mix(tint, vec3(1.0), 0.45) * 4.0, core);
	ALPHA = clamp((core + halo * 0.8) * along, 0.0, 1.0);
}
