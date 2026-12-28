// Positions are in survey metres in both renderers. The first component
// gives distance to the worn centre line, the second measures wheel travel
// and the third is the spread of the aggregate at this section of the road.
vec3 freight_path(vec2 point, vec2 a, vec2 b, float length_already, float radius, vec3 old){
	vec2 line = b-a;
	float t = clamp(dot(point-a,line)/dot(line,line),0.,1.);
	float station = length_already+t*length(line);
	float wander = .185*sin(station*.178)+.069*sin(station*.491);
	vec2 side = vec2(-line.y,line.x)/length(line);
	float d = length(point-a-t*line+side*wander);
	return d < old.x ? vec3(d,station,radius) : old;
}

vec3 freight_access(vec2 point){
	vec3 road = vec3(200.,0.,0.);
	vec2 p = point-vec2(-713.,-3533.);
	if(max(abs(p.x-93.),abs(p.y-29.))<104.){
		// West checkpoint, pump lane and the transfer line at the north shops.
		road = freight_path(p,vec2(4.,-10.81),vec2(24.1,-9.84),0.,4.76,road);
		road = freight_path(p,vec2(24.1,-9.84),vec2(116.1,-9.91),20.13,4.31,road);
		road = freight_path(p,vec2(26.9,-52.1),vec2(109.5,-51.36),4.,4.56,road);
		road = freight_path(p,vec2(6.1,-25.3),vec2(33.31,-24.96),22.,3.74,road);
		// Pits, south slope and the road to the recovery sling.
		road = freight_path(p,vec2(150.18,7.3),vec2(150.47,44.1),0.,6.87,road);
		road = freight_path(p,vec2(150.47,44.1),vec2(150.13,75.82),36.8,6.15,road);
		road = freight_path(p,vec2(150.13,75.82),vec2(157.7,97.8),68.53,5.31,road);
		road = freight_path(p,vec2(157.7,97.8),vec2(188.4,109.),91.78,4.38,road);
		road = freight_path(p,vec2(107.7,73.14),vec2(134.13,67.05),11.,4.74,road);
		road = freight_path(p,vec2(134.13,67.05),vec2(145.65,50.2),38.12,3.71,road);
	}
	p = point-vec2(-19.,-2299.);
	if(max(abs(p.x-46.),abs(p.y-13.))<56.){
		road = freight_path(p,vec2(5.16,36.11),vec2(19.56,-3.73),0.,4.68,road);
		road = freight_path(p,vec2(19.56,-3.73),vec2(27.68,-10.65),42.36,4.47,road);
		road = freight_path(p,vec2(27.68,-10.65),vec2(47.8,-10.41),53.03,4.07,road);
		road = freight_path(p,vec2(47.8,-10.41),vec2(69.21,-.45),73.15,4.48,road);
	}
	p = point-vec2(-56.,-1943.);
	if(max(abs(p.x+16.),abs(p.y-97.))<26.){
		road = freight_path(p,vec2(-8.41,116.11),vec2(-15.34,103.71),0.,4.73,road);
		road = freight_path(p,vec2(-15.34,103.71),vec2(-16.03,84.82),14.2,4.13,road);
		road = freight_path(p,vec2(-16.03,84.82),vec2(-20.71,78.38),33.1,4.17,road);
	}
	p = point-vec2(-993.,-6619.);
	if(max(abs(p.x-47.),abs(p.y-24.))<65.){
		road = freight_path(p,vec2(26.95,48.1),vec2(45.31,44.72),0.,6.13,road);
		road = freight_path(p,vec2(45.31,44.72),vec2(54.61,30.97),18.67,6.47,road);
		road = freight_path(p,vec2(54.61,30.97),vec2(55.2,3.9),35.27,5.87,road);
		road = freight_path(p,vec2(55.2,3.9),vec2(54.1,-14.15),62.34,5.12,road);
		road = freight_path(p,vec2(34.45,49.18),vec2(53.46,67.43),11.14,4.11,road);
		road = freight_path(p,vec2(53.46,67.43),vec2(73.64,72.91),37.5,4.45,road);
	}
	p = point-vec2(-824.,7559.);
	if(max(abs(p.x-45.),abs(p.y-8.))<47.){
		// Ambulances turn up the central aisle. Water freight bypasses the infirmary.
		road = freight_path(p,vec2(14.72,24.39),vec2(39.18,28.88),0.,4.54,road);
		road = freight_path(p,vec2(39.18,28.88),vec2(49.89,24.96),24.87,4.66,road);
		road = freight_path(p,vec2(49.89,24.96),vec2(51.13,12.07),36.27,4.017,road);
		road = freight_path(p,vec2(51.13,12.07),vec2(51.83,-10.24),49.22,3.711,road);
		road = freight_path(p,vec2(50.61,25.41),vec2(62.36,28.02),0.,4.13,road);
		road = freight_path(p,vec2(62.36,28.02),vec2(68.66,23.04),12.04,4.52,road);
		road = freight_path(p,vec2(68.66,23.04),vec2(69.81,9.86),20.07,4.24,road);
	}
	p = point-vec2(-237.,5742.);
	if(max(abs(p.x+48.),abs(p.y+7.))<35.){
		// The supply truck turned right off the road at the dance hall.
		// Its wheel marks stop at the rail shoulder. A west spur climbs to the vines.
		road = freight_path(p,vec2(-35.99,8.71),vec2(-35.18,.173),0.,4.102,road);
		road = freight_path(p,vec2(-35.18,.173),vec2(-31.52,-7.72),8.58,4.392,road);
		road = freight_path(p,vec2(-31.52,-7.72),vec2(-24.352,-17.521),17.28,3.955,road);
		road = freight_path(p,vec2(-36.465,5.94),vec2(-41.307,-1.355),0.,3.336,road);
		road = freight_path(p,vec2(-41.307,-1.355),vec2(-42.96,-11.711),8.76,3.543,road);
		road = freight_path(p,vec2(-42.632,-1.31),vec2(-55.278,-3.36),0.,3.65,road);
		road = freight_path(p,vec2(-55.278,-3.36),vec2(-61.628,-9.83),12.81,4.241,road);
		road = freight_path(p,vec2(-61.628,-9.83),vec2(-65.71,-16.03),21.874,3.753,road);
	}
	return road;
}
