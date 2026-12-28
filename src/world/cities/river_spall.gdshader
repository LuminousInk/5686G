shader_type spatial;

// Water damage, detached render, exposed brick and drips below parapets.
// Use the same metres on every wall pieced together from separate panels.
uniform sampler2D plaster : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D brick : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D damp : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_scan : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float water_level = -6.79;
varying vec3 surface;
varying vec3 axis;

void vertex(){
	surface = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	axis = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment(){
	vec2 wall = vec2(abs(axis.x)>.68 ? surface.z : surface.x, surface.y);
	vec2 u = abs(axis.y)>.66 ? surface.xz : wall;
	vec4 chalk = texture(plaster,u*.292);
	vec4 brickwork = texture(brick,vec2(1.,.93)*u*.213);
	vec4 moss = texture(damp,u*.155);
	float rain = texture(damp,u*vec2(.52,.054)+.16).a;
	float blot = texture(damp,u*vec2(.086,.067)+.13).a;
	float peeled = 1.-smoothstep(.388,.51,chalk.a+.36*(blot-.52)+.14*(moss.a-.51));
	float stain = smoothstep(.46,.763,.39*moss.a+.61*rain+.26*(blot-.45));
	// The pool sits at -6.79 m on the district datum.
	float above = surface.y-water_level;
	float line = above + .86*(moss.a-.49) + .32*rain;
	float flood = 1.-smoothstep(1.51,1.68,line);
	float green = 1.-smoothstep(.1,1.29,line);
	float salt = 1.-smoothstep(.0,.177,abs(line-1.8));
	float burn = smoothstep(.48,.71,blot+.21*rain-.09);
	vec3 base = pow(COLOR.rgb,vec3(1.81));
	vec3 old = mix(chalk.rgb*1.09,moss.rgb,.19);
	vec3 tint = base*(.255+old*1.21);
	vec3 clay = brickwork.rgb*vec3(.97,.79,.65)*(.71+.37*moss.a);
	tint = mix(tint,clay,.88*peeled);
	tint *= mix(vec3(1.),vec3(.45,.372,.308),stain);
	tint *= 1.-.48*burn;
	tint *= 1.-.36*flood;
	tint = mix(tint,tint*.33+vec3(.021,.029,.008),.78*green);
	tint += vec3(.093,.071,.034)*salt;
	ALBEDO = tint;
	NORMAL_MAP = texture(normal_scan,u*.292).rgb;
	NORMAL_MAP_DEPTH = mix(1.42,.43,smoothstep(12.,60.,length(VERTEX)));
	ROUGHNESS = .92-.39*green;
	AO = clamp(.95-.3*burn-.19*peeled,.38,1.);
}
