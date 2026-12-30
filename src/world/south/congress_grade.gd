extends RefCounted

# Austin in the same local axes as the surveyed city atlas. The street and
# river approaches use the very same 8 m samples as the Terrain3D colliders.
const RIVER := Vector3(8,-14.7,3456)
const LANDING := -12.
const STREETS := [
	[8,3330,8,3428],[8,3484,8,3536],
	[-82,3361,42,3361],[-86,3390,42,3390],
	[-87,3419,38,3419],[-60,3343,-60,3419],
	[-25,3348,-25,3389],[39,3341,39,3394]
]


static func ground(p: Vector2, source: float, river: bool) -> float:
	var x := p.x
	var z := p.y
	var edge := smoothstep(-148.,-82.,x)*(1.-smoothstep(72.,88.,x))
	edge *= smoothstep(3200.,3272.,z)*(1.-smoothstep(3496.,3616.,z))
	if edge<=0.:
		return source
	# Rounded approaches, with flat benches under each row of shop fronts.
	var street := -7.-1.65*smoothstep(3352.,3368.,z)-1.7*smoothstep(3384.,3400.,z)
	street -= 1.65*smoothstep(3408.,3424.,z)
	street -= 6.*smoothstep(3496.,3584.,z)
	if river:
		# The washed-out banks end short of the rail line on the east.
		var dy := absf(z-RIVER.z+2.8*sin((x-8.)*.063))
		var cut := smoothstep(-88.,-62.,x)*(1.-smoothstep(16.,32.,x))
		street -= 6.8*cut*(1.-smoothstep(9.,23.,dy))
	# Keep the Capitol plaza level. Ease the highway down separately, with
	# the two shoulders on the same grade and the market outside the cut.
	var causeway := -7.-15.*smoothstep(3304.,3432.,z)
	causeway = lerpf(causeway,source,smoothstep(3496.,3592.,z))
	var inset := 8.*smoothstep(3400.,3416.,z)+8.*(1.-smoothstep(3312.,3336.,z))
	var highway := smoothstep(32.+inset,48.+inset,x)*smoothstep(3304.,3328.,z)
	return lerpf(source,lerpf(street,causeway,highway),edge)
