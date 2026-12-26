shader_type spatial;
render_mode unshaded, fog_disabled;
uniform vec4 color : source_color;
uniform float value;
void fragment() {
    ALBEDO = SCREEN_UV.x < 0.5 ? color.rgb : vec3(value);
}
