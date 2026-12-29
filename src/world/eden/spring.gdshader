shader_type spatial;
render_mode cull_back, depth_draw_never;

// A shallow spring under the trees. The basin is fed by a clean seep, so
// the red sediment of the main rivers would be out of place. Keep the bed
// and lower hull visible through the shallows. Forward+ uses reverse Z.
uniform sampler2D ripples : repeat_enable, filter_linear_mipmap;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear_mipmap;
varying vec3 waterline;
varying vec3 basin;

void vertex(){
	basin = VERTEX;
	waterline = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}

float bed(vec2 uv, mat4 inv){
	float z = textureLod(scene_depth,uv,0.).r;
	vec4 p = inv * vec4(uv*2.-1.,z,1.);
	return -p.z / max(p.w,.00001);
}

void fragment(){
	// Trim the sides and underside of the original box at the concrete lip.
	// The back shore rises through the surface on its own.
	if (abs(basin.x)>6.62 || basin.z>7.68 || basin.y<.17) {
		discard;
	}
	float path = clamp(bed(SCREEN_UV,INV_PROJECTION_MATRIX)+VERTEX.z,0.,16.);
	float depth = path * max(.08,abs(dot(VIEW_MATRIX[1].xyz,VIEW)));
	vec2 uv = waterline.xz;
	vec2 a = texture(ripples,uv*vec2(.18,.41)+TIME*vec2(.016,.031)).rg*2.-1.;
	vec2 b = texture(ripples,uv.yx*vec2(.096,.22)-TIME*vec2(.027,.011)).rg*2.-1.;
	vec2 chop = (a+b.yx)*vec2(.13,.2);
	NORMAL = mat3(VIEW_MATRIX) * normalize(vec3(chop.x,1.,chop.y));
	float glass = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
	vec2 bent = clamp(SCREEN_UV+chop*.021*smoothstep(.01,.56,path),vec2(.0001),vec2(.9999));
	vec2 sample_at = mix(SCREEN_UV,bent,smoothstep(.02,.21,bed(bent,INV_PROJECTION_MATRIX)+VERTEX.z));
	vec3 floor_light = textureLod(scene_color,sample_at,0.).rgb;
	vec3 transmission = exp(-path * vec3(2.93,1.22,1.46));
	float light = smoothstep(.04,.68,depth);
	vec3 travertine = mix(vec3(.09,.39,.30),vec3(.008,.20,.19),light);
	float shore = 1.-smoothstep(.008,.085,abs(depth-.056-.026*a.y));
	float beads = shore*smoothstep(.045,.44,a.x+b.y)*.62;
	ALBEDO = mix(travertine*(1.-transmission),vec3(.54,.77,.63),beads);
	EMISSION = floor_light*transmission*(1.-glass)*(1.-beads)
		+ vec3(.006,.148,.137)*(1.-transmission)*(.87+chop.x*.63);
	ROUGHNESS = clamp(.165+.1*b.y+beads,.07,.57);
	SPECULAR = .49;
	ALPHA = smoothstep(.0,.027,path);
}
