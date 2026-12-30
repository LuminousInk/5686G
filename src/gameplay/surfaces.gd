class_name YardSurfaces
extends RefCounted

# What is under a boot or a falling casing. The yard's ground is one flat collider, so the ballast, the sleepers and
# the engine-shed floor are read from the same plan that laid them.
const FEET := {"dirt":"step.dirt","ballast":"step.ballast","wood":"step.plank","metal":"step.metal","tin":"step.metal","stone":"step.concrete","brick":"step.brick"}
static var lines: Array[PackedVector2Array] = []
static var bays := {}


static func plan(yard: Dictionary) -> void:
	bays = {"near":float(yard.front)-.5,"far":float(yard.rear)+.8,"from":float(yard.angles[0])-yard.pitch*.5,"to":float(yard.angles[-1])+yard.pitch*.5}
	lines.clear()
	for id in yard.get("routes",{}):
		var line := PackedVector2Array()
		for point in yard.routes[id]:
			line.append(Vector2(point[0],point[1]))
		lines.append(line)


# Metres from a point on the ground to the middle of the nearest track.
static func to_track(at: Vector2) -> float:
	var best := INF
	for line in lines:
		for i in range(1,line.size()):
			best = minf(best,at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at,line[i-1],line[i])))
	return sqrt(best)


static func ground(body: Object, at: Vector3, normal := Vector3.UP) -> String:
	if body==null:
		return "dirt"
	var id := String(body.name) if body is Node else ""
	if id=="Turntable":
		return "wood"
	if id=="RoundhouseBays":
		return "stone" if normal.y>.7 else "brick"
	if id not in ["DepotYard","Rails","Sidings"]:
		var kind := Feel.surface(body)
		return "dirt" if kind in ["blood","ichor",""] else kind
	var flat := Vector2(at.x,at.z)
	var far := flat.length()
	if not bays.is_empty() and far>bays.near and far<bays.far:
		var turn := rad_to_deg(atan2(flat.x,-flat.y))
		if turn>bays.from and turn<bays.to:
			return "stone"
	var off := to_track(flat) if flat.length_squared()<14400 else INF
	if off<.95:
		# Sleepers lie every sixty centimetres or so. The rest is stone between them.
		return "wood" if fposmod(at.x+at.z,.62)<.24 else "metal" if id=="Rails" and off>.62 else "ballast"
	return "ballast" if off<1.75 else "dirt"
