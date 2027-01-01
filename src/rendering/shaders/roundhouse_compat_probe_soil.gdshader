shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#define LS_DYNAMIC_PROBE
#define LS_SOIL_NORMAL
#include "res://rendering/shaders/roundhouse_hybrid_compat_object.gdshaderinc"
