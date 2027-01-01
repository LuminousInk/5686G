extends RefCounted

# Cut and fill at the east edge of the original Capitol pad. Rows are
# depot-local Z, columns X = 56, 64, 72, 80 m. Positive centimetres add
# soil. These are offsets on the 8 m ground lattice, never deck heights.
# The largest cuts stay beneath the paved centre. The shallow fill at
# the outside keeps the exposed step walkable on both sides.
const EAST_FILL_CM := {
	3248:Vector4i(0,-14,-69,0),
	3256:Vector4i(0,-14,-67,-6),
	3264:Vector4i(0,0,-23,0),
	3272:Vector4i(11,11,0,0),
	3280:Vector4i(11,11,7,7),
	3288:Vector4i(11,11,7,7),
	3296:Vector4i(3,0,7,7),
	3304:Vector4i(0,0,2,0),
	3352:Vector4i(0,-55,0,0),
	3360:Vector4i(0,-160,12,0),
	3368:Vector4i(-10,-116,10,0),
	3376:Vector4i(-3,-107,6,0),
	3384:Vector4i(0,0,4,0),
}

# The shallow saddle south of Austin crosses both carriageways. Limit
# the cut to the two columns beneath I-35, leaving the outside banks
# intact. Rows run from station 3344 to 3296 in 8 m steps.
const SADDLE_CUT_CM := [
	Vector2i(0,4),Vector2i(0,26),Vector2i(17,21),Vector2i(4,16),
	Vector2i(3,24),Vector2i(0,18),Vector2i(0,17)]


static func offsets(profile) -> Dictionary:
	var result := {}
	var step: int = profile.STEP
	var origin := Vector2i(profile.depot.x,profile.depot.z)
	for i in SADDLE_CUT_CM.size():
		var cut: Vector2i = SADDLE_CUT_CM[i]
		var west := origin+Vector2i(104,4016+i*step)
		if cut.x:
			result[west] = -.01*cut.x
		result[west+Vector2i.RIGHT*step] = -.01*cut.y
	# The alternate Congress grade owns its whole apron.
	if not profile.austin:
		for z: int in EAST_FILL_CM:
			var row: Vector4i = EAST_FILL_CM[z]
			for i in 4:
				if row[i]!=0:
					result[origin+Vector2i(56+i*step,z)] = row[i]*.01
	# On the original San Antone apron the high diagonal emerges in
	# the outside lane 124 m south of station zero. Ease it below the
	# stripe and carry the shoulder into the bank over two more rows.
	if not profile.antone:
		var corner := origin+Vector2i(-832,7480)
		result[corner] = -.38
		result[corner+Vector2i(step,0)] = .10
		result[corner+Vector2i(step,step)] = -.17
		result[corner+Vector2i(step,2*step)] = -.14
	for site in profile.pullouts:
		driveway(result,profile,Vector2(site.x,site.z),site.yaw,step)
	return result


# A rotated driveway can put the high corners of a saddle on Jolt's
# diagonal. Ease both ends only if the ridge exceeds a walking step and
# both are on the flare. Keep the forecourt, planner and anchors fixed.
static func driveway(result: Dictionary, profile, center: Vector2, yaw: float, step: int) -> void:
	var flare := Rect2(-22,10,44,13)
	var grid := Vector2i((center/step).round())
	for i in range(-4,4):
		for j in range(-4,4):
			var a := (grid+Vector2i(i,j))*step
			var b := a+Vector2i.ONE*step
			if not flare.has_point((Vector2(a)-center).rotated(yaw)):
				continue
			if not flare.has_point((Vector2(b)-center).rotated(yaw)):
				continue
			var high: float = profile.ground(a.x,a.y)+profile.ground(b.x,b.y)
			var low: float = profile.ground(a.x,b.y)+profile.ground(b.x,a.y)
			var bend := .5*(high-low)
			if bend>.35:
				var cut := minf(bend-.16,.36)
				result[a] = minf(result.get(a,0.),-cut)
				result[b] = minf(result.get(b,0.),-cut)
