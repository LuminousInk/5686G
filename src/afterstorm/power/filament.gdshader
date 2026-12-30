shader_type spatial;
render_mode cull_disabled;
uniform float time;
uniform float power;
uniform float wind;
uniform float direction;
// Per vertex the red channel carries position along the line and the green
// channel the slack at that point. Blue separates bulbs, sockets and cable.
void vertex() {
	float phase = time*2.3+COLOR.r*4.0;
	float gust = sin(phase)+0.28*sin(phase*1.73);
	float weight = COLOR.g;
	float deflection = weight*wind*(.034+.022*gust);
	VERTEX.x += deflection*.32;
	VERTEX.z += deflection;
	VERTEX.y += weight*wind*.009*sin(phase*2.);
}
void fragment() {
	float ceramic = step(.23,COLOR.b);
	float bulb = step(.74,COLOR.b);
	float station = mix(COLOR.r,1.-COLOR.r,step(.5,direction));
	float on = smoothstep(.0,.12,power*1.15-station);
	vec3 cable = mix(vec3(.027,.021,.016),vec3(.18,.091,.036),ceramic);
	ALBEDO = mix(cable,vec3(.34,.28,.18),bulb);
	METALLIC = .08+.59*ceramic-.62*bulb;
	ROUGHNESS = .72-.26*ceramic-.18*bulb;
	vec3 hot = vec3(1.,.50,.155);
	float skirt = pow(max(dot(NORMAL,VIEW),0.),2.);
	EMISSION = hot * bulb * (1.6+4.15*skirt) * on;
}
