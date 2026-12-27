// Mixed dirt along both sides of the edge of the baked depot apron.
// Project in game metres so the same grain continues onto the height field.
vec3 yard_fill(vec2 p, sampler2D sediment_map) {
	vec2 wing = mat2(vec2(.6,-.8),vec2(.8,.6))*p;
	float sand = texture(sediment_map,p*.173).r;
	float stones = texture(sediment_map,wing*.072+vec2(.14,.53)).g;
	float wash = texture(sediment_map,p*.021).g;
	float stain = smoothstep(.113,.303,sand*.52+stones*.41+wash*.38);
	vec3 grain = mix(vec3(.079,.049,.029),vec3(.156,.114,.072),stain);
	return grain*clamp(.59+.65*stones+1.32*sand+.67*wash,.52,1.43);
}
