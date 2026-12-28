shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

// One quad stretched along the shot and turned to the eye. It never gets thinner
// than a few pixels, so the far end stays a line instead of breaking into dots.
uniform vec3 from;
uniform vec3 finish;
uniform float fade = 1.0;
uniform float wide = 0.05;

void vertex() {
	vec3 a = (VIEW_MATRIX * vec4(from, 1.0)).xyz;
	vec3 b = (VIEW_MATRIX * vec4(finish, 1.0)).xyz;
	b = mix(a, b, b.z > -0.05 ? clamp((-0.05 - a.z) / (b.z - a.z), 0.0, 1.0) : 1.0);
	vec3 at = mix(a, b, UV.y);
	vec3 side = normalize(cross(b - a, at));
	float pixel = -at.z * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	VERTEX = at + side * (UV.x - 0.5) * max(wide, abs(pixel) * 9.0);
}

void fragment() {
	float off = abs(UV.x - 0.5) * 2.0;
	float core = smoothstep(0.34, 0.12, off);
	float halo = pow(1.0 - off, 2.4);
	float shown = fade * fade;
	ALBEDO = (vec3(1.0, 0.62, 0.46) * core * 3.2 + vec3(1.0, 0.07, 0.02) * halo * 2.6) * shown;
	ALPHA = clamp(core + halo, 0.0, 1.0);
}
