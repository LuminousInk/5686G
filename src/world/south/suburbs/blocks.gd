extends RefCounted

# Surveyed lot centres and points on the existing carriageway, in depot XZ.
# A row is one dwelling. The condition is an intended source role until the
# integration owner has reviewed and supplied the exact architecture.
const EMPTY := "LS-8433035F49"
const CABIN := "LS-C1CF633715"
const ROADS := {"river_walk":"antone","capitol":"sh130","boneyard":"i35"}
const LOTS := {
	# East of the old wards. Stagger the drive gaps along the bend on
	# surveyed street (-373,7492) -> (-331,7500) -> (-306,7511) -> (-222,7530).
	"river_walk":[
		[EMPTY,-365.62,7507.66,-363.00,7493.90],
		[CABIN,-352.99,7512.10,-350.00,7496.38],
		[EMPTY,-340.04,7513.55,-337.00,7498.86],
		[EMPTY,-326.98,7515.97,-321.74,7504.07],
		[EMPTY,-313.71,7522.88,-308.78,7509.78],
		[CABIN,-296.83,7529.48,-293.30,7513.87],
		[EMPTY,-279.47,7534.43,-275.72,7517.85],
		[EMPTY,-265.58,7536.55,-262.05,7520.94],
		[CABIN,-243.43,7538.48,-240.56,7525.80],
		[EMPTY,-357.01,7478.76,-360.00,7494.48],
		[EMPTY,-338.19,7483.36,-341.00,7498.10],
		[EMPTY,-276.54,7503.31,-279.63,7516.97],
		[CABIN,-263.72,7501.08,-267.91,7519.62],
		[EMPTY,-246.80,7507.99,-250.33,7523.59],
		# Second pocket on the northeast diagonal, with the corner
		# left clear between the two facing pairs.
		[EMPTY,-207.78,7172.31,-213.56,7159.56],
		[CABIN,-196.32,7166.03,-201.68,7154.18],
		[EMPTY,-179.56,7161.73,-186.15,7147.15],
		[EMPTY,-167.68,7156.36,-174.28,7141.78],
		[EMPTY,-200.65,7139.45,-195.29,7151.29],
		[CABIN,-155.30,7115.63,-148.70,7130.20]
	],
	# SH 130 east of the Capitol. Leave a deeper court at the south end
	# and a short facing row across the road, outside COTA's reservation.
	"capitol":[
		[EMPTY,593.86,3468.65,612.78,3470.35],
		[CABIN,631.23,3477.33,612.31,3475.61],
		[EMPTY,645.71,3461.31,613.83,3458.52],
		[EMPTY,597.60,3412.24,617.54,3413.80],
		[EMPTY,599.70,3397.91,618.65,3399.33],
		[CABIN,600.76,3383.49,619.71,3384.86],
		[EMPTY,596.61,3371.35,620.55,3373.01],
		[EMPTY,602.49,3358.59,621.45,3359.85],
		[CABIN,603.34,3345.48,622.30,3346.68],
		[EMPTY,604.15,3332.37,623.12,3333.52],
		[CABIN,597.86,3320.17,623.81,3321.67],
		[EMPTY,604.51,3308.72,624.48,3309.81],
		[EMPTY,603.21,3295.51,625.18,3296.64],
		[EMPTY,604.36,3282.43,625.84,3283.47],
		[CABIN,602.53,3267.91,626.51,3268.98],
		[EMPTY,595.16,3253.18,627.13,3254.49],
		[CABIN,640.14,3365.07,621.18,3363.80],
		[EMPTY,642.01,3351.92,622.05,3350.63],
		[EMPTY,641.84,3338.63,622.88,3337.47],
		# A single rear lot set back across the service gap.
		[EMPTY,590.69,3339.43,622.79,3338.78]
	],
	# Temple north approach, beyond the Main Street lots. Opposite rows
	# keep the I-35 traffic lanes and the east gate sightline open.
	"boneyard":[
		[CABIN,244.00,-39.14,224.00,-39.14],
		[EMPTY,246.00,-52.50,224.00,-52.50],
		[EMPTY,243.00,-67.34,224.00,-67.34],
		[EMPTY,243.00,-80.70,224.00,-80.70],
		[CABIN,243.00,-98.68,224.00,-98.52],
		[EMPTY,203.00,-42.11,224.00,-42.11],
		[EMPTY,202.00,-55.47,224.00,-55.47],
		[CABIN,202.00,-68.83,224.00,-68.83],
		[EMPTY,202.00,-82.19,224.00,-82.19],
		[EMPTY,202.00,-95.48,224.00,-95.55],
		# The paired lots taper to one side as I-35 bends northwest.
		[CABIN,201.84,-109.02,223.83,-109.80],
		[EMPTY,245.74,-112.66,223.75,-111.75],
		[EMPTY,199.11,-121.53,223.03,-123.46],
		[EMPTY,241.97,-125.00,223.03,-123.46],
		[EMPTY,199.79,-134.35,221.62,-137.08],
		[CABIN,195.02,-152.08,218.62,-156.42],
		[EMPTY,194.41,-165.12,215.89,-169.88],
		[EMPTY,190.89,-179.61,212.17,-185.19],
		[EMPTY,185.71,-197.72,206.74,-204.20],
		[CABIN,181.62,-210.39,202.47,-217.42]
	]
}


static func grade(profile,p: Vector2,cache: Dictionary) -> float:
	return profile.grade(p.x+profile.depot.x,p.y+profile.depot.z,cache)-profile.depot.y


# Each triangle minus the tilted floor is linear. Its extremes occur at
# corners, cuts through the projected perimeter or enclosed grid vertices.
static func support_points(centre: Vector2,basis: Basis,step: float) -> Array[Vector2]:
	var side := Vector2(basis.x.x,basis.x.z)*4.4
	var front := Vector2(basis.z.x,basis.z.z)*5.5
	var corners: Array[Vector2] = [centre-side-front,centre-side+front,centre+side+front,centre+side-front]
	var points: Array[Vector2] = []
	for i in corners.size():
		var a := corners[i]
		var b := corners[i-1]
		points.append(a)
		for axis: Vector2 in [Vector2.RIGHT,Vector2.DOWN,Vector2.ONE,Vector2(1,-1)]:
			var u := a.dot(axis)
			var v := b.dot(axis)
			for k in range(floori(minf(u,v)/step)+1,ceili(maxf(u,v)/step)):
				points.append(a.lerp(b,(k*step-u)/(v-u)))
	var extent := side.abs()+front.abs()
	var lo := (centre-extent)/step
	var hi := (centre+extent)/step
	var inverse := Transform2D(side,front,Vector2.ZERO).affine_inverse()
	for x in range(ceili(lo.x),floori(hi.x)+1):
		for z in range(ceili(lo.y),floori(hi.y)+1):
			var p := Vector2(x,z)*step
			var local := (inverse*(p-centre)).abs()
			if maxf(local.x,local.y)<=1.:
				points.append(p)
	return points


# Relief.grade and Terrain3D's Jolt surface split each quad on opposite
# diagonals. Bound the embed against both using the same immutable heights.
static func support_range(profile,centre: Vector2,basis: Basis,slope: Vector2,cache: Dictionary) -> Vector2:
	var step: float = profile.STEP
	var depot := Vector2(profile.depot.x,profile.depot.z)
	var origin := centre+depot
	var low := INF
	var high := -INF
	for p in support_points(origin,basis,step):
		var corner := (p/step).floor()*step
		var uv := (p-corner)/step
		var a := grade(profile,corner-depot,cache)
		var b := grade(profile,corner-depot+Vector2.RIGHT*step,cache)
		var c := grade(profile,corner-depot+Vector2.DOWN*step,cache)
		var d := grade(profile,corner-depot+Vector2.ONE*step,cache)
		var alt := a*(1.-maxf(uv.x,uv.y))+d*minf(uv.x,uv.y)+b*maxf(uv.x-uv.y,0.)+c*maxf(uv.y-uv.x,0.)
		var h := grade(profile,p-depot,cache)
		var rise := (p-origin).dot(slope)
		low = minf(low,minf(h,alt)-rise)
		high = maxf(high,maxf(h,alt)-rise)
	return Vector2(low,high)


# Fit the full 110% intake envelope to its own patch of the terrain lattice.
# One rigid transform for the house and its real triangle collision. Never
# flatten the parcel or write into the terrain or the shared relief cache.
static func foundation(profile,row: Array,cache: Dictionary) -> Dictionary:
	var centre := Vector2(row[1],row[2])
	var road := Vector2(row[3],row[4])
	var forward := centre.direction_to(road)
	var side := Vector2(forward.y,-forward.x)
	var dx := 0.
	var dz := 0.
	var samples := []
	for x in [-4.4,0.,4.4]:
		for z in [-5.5,0.,5.5]:
			var h := grade(profile,centre+side*x+forward*z,cache)
			dx += h*x
			dz += h*z
			samples.append(Vector3(x,h,z))
	dx /= 6.*4.4*4.4
	dz /= 6.*5.5*5.5
	var slope := side*dx+forward*dz
	if not slope.is_finite() or slope.length()>.125:
		return {}
	var normal := Vector3(-slope.x,1.,-slope.y).normalized()
	var basis := Basis.looking_at(Vector3(forward.x,dz,forward.y),normal,true)
	var low := INF
	var high := -INF
	for sample: Vector3 in samples:
		var intercept := sample.y-sample.x*dx-sample.z*dz
		low = minf(low,intercept)
		high = maxf(high,intercept)
	if not is_finite(low) or high-low>.19:
		return {}
	var support := support_range(profile,centre,basis,slope,cache)
	var span := support.y-support.x
	if not support.is_finite() or span>.24-.012:
		return {}
	# Retain the usual footing where possible. On tighter lots split the
	# remaining tolerance equally between the .012 and .24 m limits.
	var embed := minf(.063,(.24+.012-span)*.5)
	var pose := Transform3D(basis,Vector3(centre.x,support.x-embed,centre.y))
	return {"pose":pose,"variation":high-low,"setback":centre.distance_to(road)}


static func survey(profile,id: String) -> Array:
	var plots := []
	var cache := {}
	for row: Array in LOTS.get(id,[]):
		var plot := foundation(profile,row,cache)
		if plot.is_empty():
			return []
		plot.tag = row[0]
		plots.append(plot)
	return plots
