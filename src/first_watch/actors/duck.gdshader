shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 dye : source_color;
uniform vec3 band : source_color;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	// Continuous panels share UV swatches. UV.y carries the baked seam shade.
	int swatch = int(floor(UV.x * 12.0));
	vec3 c = dye;
	if (swatch == 1) c *= 0.55;
	if (swatch == 2) c = vec3(0.54,0.39,0.22);
	if (swatch == 3) c = vec3(0.103,0.051,0.026);
	if (swatch == 4) c = vec3(0.52,0.30,0.11);
	if (swatch == 5) c = vec3(0.066,0.066,0.036);
	if (swatch == 10) c = band;
	float m = 0.98 + sin(dot(local, vec3(67.0,39.0,108.0))) * 0.025;
	ALBEDO = c * clamp(UV.y,0.4,1.2) * m;
	ROUGHNESS = swatch == 4 ? 0.4 : 0.87;
	METALLIC = swatch == 4 ? 0.72 : 0.0;
	SPECULAR = 0.23;
}
