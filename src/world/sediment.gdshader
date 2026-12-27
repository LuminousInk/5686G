shader_type spatial;
render_mode cull_disabled;
uniform sampler2D escarpment : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D ferric : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 at;
varying vec3 face;
void vertex(){
	at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	face = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec3 tri = pow(abs(face),vec3(5.));
	tri /= dot(tri,vec3(1.));
	vec3 p = at*vec3(.206,.319,.206);
	vec3 rock = tri.y*texture(escarpment,p.xz).rgb+tri.z*texture(escarpment,p.xy).rgb+tri.x*texture(escarpment,p.zy).rgb;
	vec2 plane = abs(face.y)>.72 ? p.xz : (abs(face.z)>abs(face.x)?p.xy:p.zy);
	vec3 dust = texture(ferric,plane*.3).rgb;
	float mottling = texture(escarpment,plane*.31+p.zy*.13).g;
	float move = sin(.17*at.x+at.z*.13)+sin(at.z*.36-.084*at.x);
	float height = at.y+at.x*.019-at.z*.042 + .92*mottling + .61*rock.r + .36*move;
	vec2 crack_plane = abs(face.z)>abs(face.x) ? at.xy : at.zy;
	vec2 seam_uv = vec2(crack_plane.x*.116+rock.r*.21,crack_plane.y*.014);
	float flake_mask = texture(ferric,seam_uv).g;
	float leach = texture(escarpment,seam_uv*1.46).r;
	float depth = smoothstep(.091,.53,leach*.73+flake_mask*.83);
	float s = .71*sin(height*2.1)+.48*sin(height*5.37)+.22*sin(height*9.6);
	s += (depth-.5)*.47;
	float band = smoothstep(-.42,1.21,s);
	float crack = 1.-smoothstep(.015,.088,abs(fract(.253*height+.12)-.52));
	float fine = .72+.41*rock.r+1.17*mottling;
	vec3 ochre = mix(vec3(.139,.056,.036),vec3(.21,.113,.068),band);
	vec3 limestone = mix(vec3(.133,.092,.068),vec3(.21,.155,.108),band);
	float shale = 1.-smoothstep(375.,996.,length(at.xz-vec2(-3040.,-3550.)));
	vec3 tint = mix(ochre,limestone,COLOR.g*(1.-shale*.61));
	tint *= mix(.66+depth*.52,1.,abs(face.y));
	float top = smoothstep(.58,.93,face.y);
	tint = mix(tint,vec3(.18,.136,.087),.56*top);
	ALBEDO = tint*COLOR.r*fine*(.39+rock.r*1.75+dust.g*.79)*(1.-.26*crack);
	ROUGHNESS = .92;
	SPECULAR = .19;
	vec2 grain = texture(relief,plane).rg-.5;
	vec3 flake = tri.x*vec3(0.,grain.y,grain.x)+tri.y*vec3(grain.x,0.,grain.y)+tri.z*vec3(grain,0.);
	NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*flake*.89);
}
