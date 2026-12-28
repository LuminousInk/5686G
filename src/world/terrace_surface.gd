extends RefCounted

# Terrain3D drapes its clipmap on one shared 8 m survey. Use the addon's own
# morph coordinates. Only the height source, slope normals and fragment vary.
const VERTEX := """
#include "res://rendering/shaders/yard_fill.gdshaderinc"
#include "res://world/population/cartway.gdshaderinc"
uniform sampler2D yard_soil : source_color,filter_linear_mipmap,repeat_enable;
uniform highp sampler2D beds : filter_linear, repeat_disable;
uniform sampler2D city_grid : filter_linear_mipmap, repeat_disable;
uniform sampler2D catchment : filter_linear, repeat_disable;
uniform highp sampler2D survey : filter_linear, repeat_disable;

float elevation(vec2 p) {
	vec2 q = p + vec2(4800.,7680.);
	vec2 span = vec2(8184.,16376.);
	vec2 edge = min(q,span-q);
	float blend = smoothstep(0.,320.,min(edge.x,edge.y));
	vec2 uv = ((p+vec2(8128.,11072.))/32.+.5)/vec2(449.,705.);
	vec2 bytes = textureLod(survey,uv,0.).rg;
	float distant = (dot(bytes,vec2(255.,65280.))-220.)*(9./28.95216);
	float local = textureLod(beds,(q/8.+.5)/vec2(1024.,2048.),0.).r;
	float depot_distance = max(abs(p.x),abs(p.y));
	if (depot_distance<116.) local = depot_distance<72. ? -.27 : -.026;
	return mix(distant,local,blend);
}
"""
const SURFACE := """
	vec2 a = start_pos * _vertex_spacing;
	vec2 b = end_pos * _vertex_spacing;
	v_vertex.y = mix(elevation(a),elevation(b),vertex_lerp);
	vec2 east = vec2(max(scale,8.),0.);
	float west_slope = elevation(v_vertex.xz-east) - elevation(v_vertex.xz+east);
	float north_slope = elevation(v_vertex.xz-east.yx) - elevation(v_vertex.xz+east.yx);
	v_normal = normalize(vec3(west_slope,east.x*2.,north_slope));
	VERTEX = (VIEW_MATRIX*vec4(v_vertex,1.)).xyz;
	vec3 t = normalize(cross(v_normal,vec3(0.,0.,1.)));
	NORMAL = mat3(VIEW_MATRIX)*v_normal;
	TANGENT = mat3(VIEW_MATRIX)*t;
	BINORMAL = mat3(VIEW_MATRIX)*cross(v_normal,t);
}
"""
const FINISH := """
	float apron_distance = max(abs(pos.x),abs(pos.y));
	if (apron_distance<158.) {
		float fade = 1.-smoothstep(96.,142.,apron_distance+15.*(seams-.5));
		ALBEDO = mix(ALBEDO,yard_fill(pos,yard_soil),fade);
		ROUGHNESS = mix(ROUGHNESS,.88,fade);
		normal_rough.xz *= 1.-fade;
	}
	// On steep scarps preserve chipped edges while smoothing grazing slopes.
	vec3 plane = normalize(cross(dFdy(VERTEX),dFdx(VERTEX)));
	float facet = mix(.52,.21+.12*strata_mask,gorge);
	NORMAL = normalize(mix(NORMAL,plane,facet*cliff_mix));
	SPECULAR = .26;
	NORMAL_MAP = normalize(normal_rough.xzy)*.5+.5;
	NORMAL_MAP_DEPTH = .86;
}
"""


static func assemble(functions: String, geology: String) -> String:
	var source := preload("res://addons/terrain_3d/extras/shaders/lightweight.gdshader").code
	var header := source.left(source.find("ivec3 get_index_coord("))
	var start := source.find("void vertex() {")
	var end := source.find("// UV coordinates in region space.",start)
	assert(start>0 and end>start)
	var morph := source.substr(start,end-start)
	return header+VERTEX+functions+morph+SURFACE+"\nvoid fragment(){\nvec4 normal_rough=vec4(0.,1.,0.,.9);\n"+geology+FINISH
