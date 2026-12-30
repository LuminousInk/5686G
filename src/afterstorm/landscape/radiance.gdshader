shader_type sky;
#include "atmosphere.gdshaderinc"

// Only coarse weather changes require re-filtering the reflection map.
// The moving front and individual flashes are handled by the visible dome.
uniform float cover;

void sky() {
	vec3 source = daylight_sky(EYEDIR, vec2(0.), 1.);
	COLOR = mix(source, vec3(.29, .34, .41), cover) * .78;
}
