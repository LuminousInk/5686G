shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never, cull_disabled;
// The light a thing keeps off the ground beside it. INSTANCE_CUSTOM is half its
// width and length in metres, how far the shade reaches past it, and how dark.
varying flat vec4 made;
varying vec2 at;

void vertex() {
	made = INSTANCE_CUSTOM;
	at = VERTEX.xz * 2.0 * (made.xy + made.z);
}

void fragment() {
	// Distance outside the footprint, corners rounded, 0 underneath.
	float round_off = min(made.x, made.y) * .6;
	vec2 past = max(abs(at) - made.xy + round_off, 0.0);
	float away = clamp((length(past) - round_off) / made.z, 0.0, 1.0);
	ALBEDO = vec3(.010, .008, .006);
	// Falls fast at first and then trails off, as light round a low box does.
	ALPHA = made.w * (1.0 - away) * (1.0 - away) / (1.0 + 2.5 * away);
}
