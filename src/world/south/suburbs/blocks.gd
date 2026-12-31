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
		[EMPTY,-340.04,7513.55,-337.00,7498.86],
		[EMPTY,-326.98,7515.97,-321.74,7504.07],
		[EMPTY,-313.71,7522.88,-308.78,7509.78],
		[CABIN,-296.83,7529.48,-293.30,7513.87],
		[EMPTY,-279.47,7534.43,-275.72,7517.85],
		[EMPTY,-265.58,7536.55,-262.05,7520.94],
		[CABIN,-243.43,7538.48,-240.56,7525.80],
		[EMPTY,-276.54,7503.31,-279.63,7516.97],
		[CABIN,-263.72,7501.08,-267.91,7519.62],
		[EMPTY,-246.80,7507.99,-250.33,7523.59]
	],
	# SH 130 east of the Capitol. Leave a deeper court at the fourth door
	# and a short facing pair across the road, outside COTA's reservation.
	"capitol":[
		[EMPTY,602.49,3358.59,621.45,3359.85],
		[CABIN,603.34,3345.48,622.30,3346.68],
		[EMPTY,604.15,3332.37,623.12,3333.52],
		[CABIN,597.86,3320.17,623.81,3321.67],
		[EMPTY,604.51,3308.72,624.48,3309.81],
		[EMPTY,603.21,3295.51,625.18,3296.64],
		[EMPTY,602.86,3282.36,625.84,3283.47],
		[CABIN,602.53,3267.91,626.51,3268.98],
		[EMPTY,642.01,3351.92,622.05,3350.63],
		[EMPTY,641.84,3338.63,622.88,3337.47]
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
		[EMPTY,202.00,-95.48,224.00,-95.55]
	]
}


static func grade(profile,p: Vector2,cache: Dictionary) -> float:
	return profile.grade(p.x+profile.depot.x,p.y+profile.depot.z,cache)-profile.depot.y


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
	var pose := Transform3D(basis,Vector3(centre.x,low-.063,centre.y))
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
