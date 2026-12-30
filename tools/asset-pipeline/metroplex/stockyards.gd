extends "res://archive/metroplex/freight.gd"

# Harkins consignments still pass through both doors of the two cars.
# The western rail has torn out. The east end runs into a subsidence.
const YARD := -12.49
const LINE := -32.
const CROWN := -12.20
const AXLE := CROWN-.033
const QUAY := AXLE+1.04
const RUST_CAR := 24.
const FLAT := 38.276
const BLUE := 52.552
const SIGNAL := 62.1
const BACK := -40.8


func schedule() -> void:
	begin("stockyards")
	stream.steps.append(yard_road)
	stream.steps.append(spur)
	stream.steps.append(unloading)
	stream.steps.append(switch_house)
	stream.steps.append(manifest)
	stream.steps.append(bonded)
	stream.steps.append(waybills)
	stream.steps.append(glasshouse)
	stream.steps.append(reclaim)
	stream.steps.append(bonded_store)
	stream.steps.append(weigh_in)
	stream.steps.append(row)
	stream.steps.append(breakers)
	stream.steps.append(livestock)
	stream.steps.append(crossing)
	stream.steps.append(drover)


func yard_road() -> void:
	var road := preload("res://archive/metroplex/street.gd").new()
	road.yards()
	road.pave(self)


func spur() -> void:
	for i in 4:
		item("railbed",RUST_CAR+14.276*i,CROWN-1.634,LINE,90.)
	item("rail_shear",RUST_CAR-7.138-2.599,CROWN-1.634,LINE,90.)
	item("rail_shear",RUST_CAR+7.138*7+2.599,CROWN-1.634,LINE,-90.)
	item("freight",RUST_CAR,AXLE,LINE)
	item("flatcar",FLAT,AXLE,LINE)
	item("freight_blue",BLUE,AXLE,LINE,180.)
	item("flatcar",BLUE+14.276,AXLE,LINE)
	# Approach the iron gate through the open end. Keep the flatcar lip.
	item("shipping",BLUE+15.83,QUAY,LINE,-90.)


func unloading() -> void:
	for side in [-1.,1.]:
		var z: float = LINE+side*3.39
		pad(38.26,QUAY-.014,z,42.75,3.91)
		for x in [24.,38.276,52.552]:
			trim(Vector3(x,QUAY-.007,z+1.79*side),Vector3(14.12,.019,.094),AMBER)
		for j in 9:
			slab(Vector3(18.01+5.03*j,QUAY-.59,z+1.94*side),Vector3(.22,1.12,.21),BEAM,true,"iron")
	for x in [RUST_CAR,BLUE]:
		ramp(x,QUAY-.018,-26.67,3.2,5.82,QUAY-YARD+.025)
	item("platform_crane",FLAT,QUAY,-28.04,180.)
	item("forklift",45.23,YARD-.01,-22.59,-166.)
	item("lamp",18.32,QUAY-.02,-27.94,180.)
	item("lamp",58.69,QUAY-.02,-28.48,180.)


func switch_house() -> void:
	# The original stair starts at lintel height above the ballast.
	# Meet its foot from the back platform.
	item("switch",SIGNAL,YARD-.018,BACK)
	# Mount to the outer window post. Aim down the treads so the light
	# stays off the hill behind the house and out of the upstairs room.
	var lamp := Vector3(60.1,-6.02,-38.47)
	trim(lamp+Vector3(0,.097,-.425),Vector3(.104,.115,1.01),BEAM,"iron")
	shade(lamp,Vector3(59.84,-9.85,-38.6),"ffc079",6.2,43.)
	pad(57.9,QUAY,-38.84,2.61,3.08)
	# Plate the steep, broken tops of the surviving service stair.
	walkboard(Vector3(57.93,QUAY,-38.72),Vector3(62.54,-7.923,-38.72),1.12)
	walkboard(Vector3(39.5,QUAY-.014,-37.29),Vector3(39.5,YARD-.02,-43.14),2.54,false)
	item("cistern",15.68,YARD-.012,-45.4)


func manifest() -> void:
	item("table",20.97,QUAY,LINE-.26,180.)
	item("seat",20.96,QUAY,LINE+.52,159.)
	item("bank_lamp",21.56,QUAY+.771,LINE-.36,19.,false)
	item("daily",20.83,QUAY+.771,LINE-.27,-12.,false)
	item("locker",18.68,QUAY,LINE,-90.)
	item("case",29.29,QUAY,LINE,88.)
	item("box",28.04,QUAY,LINE+.79)
	item("box",27.25,QUAY,LINE+.72,14.)
	fixture(Vector3(21.,QUAY+2.89,LINE),"ffb364")


func bonded() -> void:
	item("parts",48.85,QUAY,LINE)
	item("box",50.65,QUAY,LINE-.85)
	item("case",57.82,QUAY,LINE-.52,90.)
	item("case",57.56,QUAY,LINE+.65,90.)
	item("box",55.65,QUAY,LINE+.76)
	fixture(Vector3(52.6,QUAY+2.89,LINE),"ffc985")


func waybills() -> void:
	# The north wall leans. The tabletop sits just below the sill.
	const DESK := -7.949
	item("table",61.44,DESK,-42.02,180.)
	item("daily",61.02,DESK+.771,-41.99,-9.,false)
	item("seat",60.79,-7.96,-40.49,143.)
	item("box",60.64,-7.96,-39.9,-7.)
	item("locker",63.42,-7.932,-42.11,180.)
	for x in [61.06,62.12]:
		trim(Vector3(x,-4.59,-41.54),Vector3(.035,.99,.035),BEAM,"iron")
	fixture(Vector3(61.58,-5.057,-41.54),"ffd285")


# Inscribe occluders only in Civic.block solid brick. Do not use an
# imported replacement's fallback box or bridge a shop entrance.
func on_landmark(id: String, part: Node3D) -> void:
	if id!=area or part.is_queued_for_deletion():
		return
	if part.get_meta("placeholder_pending",false):
		bricks(part)
	if part.get_meta("instance_id","")=="stockyards_waybill_phone":
		recovery(part,Vector3(61.83,-7.178,-42.03),"rotary","LS-19CEA5689A")


func bricks(part: Node3D) -> void:
	var tag: String = part.get_meta("asset_tag","")
	if tag not in ["landmark.saloon","landmark.harkins_shop","landmark.mireles_shop",
			"landmark.navarro_shop","landmark.harkins_wall","landmark.mireles_wall","landmark.navarro_wall"]:
		return
	var visual := part.get_node("VisualRoot")
	if not visual.has_node("Masonry"):
		return
	var dims: Array = part.get_meta("fallback_greybox").size
	var size := Vector3(dims[0],dims[1],dims[2])
	var mask := OccluderInstance3D.new()
	var solid := BoxOccluder3D.new()
	solid.size = size-Vector3.ONE*.31
	mask.occluder = solid
	mask.position.y = size.y*.5
	mask.visible = near
	visual.add_child(mask)
	walls.append(mask)


# The storefronts carry deep foundations. Align the sill of each to
# the same walk, with a parallel delivery apron on the tower side.
func row() -> void:
	const WALK := -12.35
	item("unload",46.17,WALK-3.189,-58.42,180.)
	item("smith",55.34,WALK-3.001,-57.65,180.)
	item("crewhouse",60.93,WALK-3.001,-57.17,180.)
	item("loans",69.71,WALK-3.189,-56.85,180.)
	pad(51.91,WALK,-54.21,23.32,3.26)
	pad(69.71,WALK,-54.21,6.47,3.26)
	item("bench",50.87,WALK,-53.43,3.)
	item("soda",58.61,WALK,-53.36)
	item("lamp",41.21,WALK,-53.88)
	item("refuse",54.,YARD-.021,-52.13,0.,false)
	item("stop",59.76,ground(59.76,47.65)-.022,47.65,90.)


func breakers() -> void:
	# Set the cut frame down until all four bent rails bite into the yard.
	item("parts_car",45.6,YARD-.66,-46.52,-12.)
	item("refuse",45.58,YARD-.015,-46.74,-17.,false)
	item("bobcat",50.35,YARD-.014,-48.43,-58.)
	item("bale",43.08,YARD-.014,-41.43,-5.)
	item("bale",44.3,YARD-.014,-41.47)
	item("long_crate",46.3,YARD-.014,-41.7,-6.)
	# Four separate pads pick up the feet on the east bank.
	for x in [78.74,87.81]:
		for z in [-23.51,-14.49]:
			pad(x,-11.34,z,2.17,2.17,"746d66")
	item("tower",83.18,-11.35,-19.)


func livestock() -> void:
	# Trailer swing, loading chute, dry tractor shed. The open central
	# lane frames the blue car from the long end of the middle pens.
	item("horses",38.,YARD-.013,4.26,90.)
	item("farm_rig",34.7,YARD-.01,-3.36,-13.)
	item("carport",34.56,YARD-.01,-3.65,180.)
	item("partgate",44.53,YARD-.04,12.)
	for x in [36.67,39.33]:
		# One missing east panel gives the handler an exit at the mouth.
		for j in (3 if x<38. else 2):
			item("cattle_fence",x,YARD-.025,7.62+1.73*j,90.)
	item("lamp",41.54,YARD-.02,8.38)
	item("lamp",67.11,YARD-.02,38.87,-90.)


func crossing() -> void:
	# The last open gate faces the blue car across the truck road.
	item("partgate",63.45,YARD-.04,12.)
	item("horses",63.11,YARD-.013,2.82,-71.)
	item("long_crate",58.74,YARD-.018,4.7)
	item("case",58.36,YARD-.017,6.91,12.)
	item("box",58.56,YARD+.81,7.01,18.)
	item("lamp",57.46,YARD-.02,-10.74,180.)
	item("stop",70.57,YARD-.025,3.52)


# An old weigh gate reverses the sightline. From the stock pens the
# blue car is visible underneath. From the car the pen number is lit.
func drover() -> void:
	const CENTER := 54.
	const ARCH := 10.52
	for x in [50.,58.]:
		pad(x,YARD+.51,ARCH,.64,.65)
		slab(Vector3(x,YARD+2.33,ARCH),Vector3(.24,3.74,.26),STEEL,true,"iron")
		trim(Vector3(x,YARD+1.,ARCH),Vector3(.25,.38,.27),AMBER,"iron")
		var knee: float = x+(1.34 if x<CENTER else -1.34)
		brace(Vector3(x,YARD+2.55,ARCH),Vector3(knee,YARD+3.85,ARCH),.158,STEEL)
	slab(Vector3(CENTER,YARD+3.95,ARCH),Vector3(8.61,.28,.27),BEAM,true,"iron")
	slab(Vector3(CENTER,YARD+4.16,ARCH),Vector3(5.1,1.1,.29),OXIDE,true,"iron")
	lettering("F R E I G H T   ↑",Vector3(CENTER,YARD+4.14,ARCH+.151),.4,MILK)
	lettering("L O T   0 3",Vector3(CENTER,YARD+4.14,ARCH-.151),.4,MILK,180.)
	fixture(Vector3(CENTER,YARD+3.56,ARCH),"ffbc65")



func shade(at: Vector3, target: Vector3, tint: String, reach: float, angle: float) -> void:
	trim(at,Vector3(.58,.14,.37),STEEL,"iron")
	trim(at-Vector3.UP*.082,Vector3(.44,.035,.21),tint,"lamp")
	var pool := SpotLight3D.new()
	pool.position = at-Vector3.UP*.123
	pool.light_color = Color(tint)
	pool.spot_range = reach
	pool.spot_angle = angle
	pool.light_energy = 5.5
	pool.distance_fade_enabled = true
	pool.distance_fade_begin = 20.
	pool.distance_fade_length = 13.
	add_child(pool)
	pool.look_at(to_global(target))
