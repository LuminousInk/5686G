extends RefCounted

# Keep road metal in the ground pass so the edge inherits the height,
# LOD and contact shadows of the terrain all the way down the switchback.
const STRIPS := """
	{
		vec3 access_line = freight_access(pos);
		if(access_line.x<access_line.z+1.5 && dist_m<745.){
			float d = access_line.x;
			float travel = access_line.y;
			float fleck = tx_noise(pos*1.61);
			float drift = tx_noise(pos*.493+vec2(.29,2.3));
			float lag = tx_noise(vec2(.71*d,.284*travel));
			float patches = tx_noise(pos*.169+vec2(.38,1.96));
			float rough_h;
			float grit_h;
			vec3 rough_n;
			vec3 gravel_n;
			vec3 dirt = tx_sample(tx_detail*.251,13.,tx_dx*.251,tx_dy*.251,tx_relief_uv*.43,rough_h,rough_n);
			vec3 pebbles = tx_sample(tx_detail*.511,4.,tx_dx*.511,tx_dy*.511,tx_relief_uv*.31,grit_h,gravel_n);
			float loose = smoothstep(.234,.674,.521*patches+.357*drift+.152*grit_h+.082*fleck);
			float offset = d+.196*(drift-.5)+.074*(grit_h-.5);
			float gap = abs(offset-.959);
			float berm = smoothstep(.151,.314,gap)*(1.-smoothstep(.343,.583,gap));
			float rut = 1.-smoothstep(.078,.355,gap);
			float press = smoothstep(.107,.63,.49*lag+.36*patches+.233*grit_h);
			float tread = 1.-smoothstep(.207,.39,abs(fract(travel*5.473+.714*gap)-.5));
			float land = 1.-smoothstep(.15,.21,abs(fract(offset*8.1)-.5));
			float bed = (d+1.36*(drift-.51)+.74*(patches-.43)+.98*(grit_h-.441))/access_line.z;
			float edge = (1.-smoothstep(.32,.986,bed))*(1.-smoothstep(395.,744.,dist_m));
			vec3 track = mix(dirt*vec3(.649,.54,.48),pebbles*vec3(.712,.584,.527),loose*.72);
			float light_sand = .592+.37*patches+.314*grit_h+.121*fleck;
			vec3 stained = track*light_sand*(.883+.161*rough_h);
			stained *= 1.-.283*smoothstep(.47,.724,.47*lag+.38*fleck+.201*grit.g);
			float tyre = rut*(.168+.227*press+.179*tread*land*(1.-smoothstep(7.,29.,dist_m)));
			stained *= 1.-tyre+.161*berm*press;
			if(pos.y < -6100.) stained *= vec3(.47,.526,.494);
			ALBEDO = mix(ALBEDO,stained,edge*(.744+.224*press));
			normal_rough.xz = mix(normal_rough.xz,mix(rough_n.xy,gravel_n.xy,loose)*1.167,edge*.928);
			ROUGHNESS = mix(ROUGHNESS,clamp(.867+.19*grit_h-.37*tyre,.53,.996),edge);
			AO *= 1.-edge*(.106*(1.-rough_h)+.07*rut);
		}
	}
"""


# Leave pebbles, grease and blown grit in place, but no brush and boulders
# through the oil change lane or between the starting lights at the ring.
static func swept(p: Vector3) -> bool:
	# A clear approach for the infirmary truck. Keep the brush on both verges.
	if p.z>7548. and p.z<7588. and absf(p.x+772.88)<3.28:
		return true
	if p.z < -3590. or p.z > -3459. or p.x < -711. or p.x > -558.:
		return false
	if p.x < -590.:
		return absf(p.z+3542.81)<3.418 or (p.x> -690. and absf(p.z+3584.774)<2.96)
	return p.z> -3527. and absf(p.x+562.51)<4.42
