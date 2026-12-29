extends "res://archive/metroplex/trinity.gd"

# North side of the suspended line. The old crew lodgings face the
# station. The outside fire escape has been spliced to its maintenance run.
const HALL := -20.82
const HOUSE := HALL-3.452
const ROOF := -9.65
const PLATFORM := RAIL+19.071
const FLAG := "e9992b"
const BRICK := "935139"
const CAT := "7b7163"


func quarters() -> void:
	item("loft",72.,HOUSE,-151.6,180.)
	pad(72.,HALL-.014,-144.28,13.2,2.68)
	ramp(70.65,HALL-.018,-142.94,3.1,3.34,HALL-ground(70.65,-139.6)+.05)
	# The north upstairs gallery has lost a 6.7 m run of boards.
	# Bridge to the surviving floor at both ends, over the open room below.
	walkboard(Vector3(77.07,HOUSE+6.586,-150.39),Vector3(69.46,HOUSE+6.586,-150.39),1.71,false)
	for z in [-149.61,-151.17]:
		trim(Vector3(73.27,HOUSE+6.367,z),Vector3(7.84,.17,.11),RUST,"iron")
	# A missing flight separates the attic landing from the lower stair.
	walkboard(Vector3(73.27,HOUSE+7.59,-155.48),Vector3(76.23,HOUSE+9.54,-155.48),1.83,false)
	item("office",51.23,-20.63-3.2,-150.4)
	# The office is across a service alley. Its roof carried the stair head.
	pad(51.23,-20.693,-142.16,10.23,2.71)
	ramp(51.23,-20.69,-140.82,9.9,3.09,-20.69-ground(51.23,-137.8)+.07)
	slab(Vector3(72.,HALL+2.55,-145.92),Vector3(6.24,.53,.13),BRICK,true,"iron")
	lettering("U N I O N   R O O M S",Vector3(72.,HALL+2.56,-145.844),.288,MILK)
	fixture(Vector3(70.67,HALL+2.87,-147.35),"ffd192")


func landing(x: float, level: float, z: float) -> void:
	var c := Vector3(x,level,z)
	slab(c-Vector3.UP*.112,Vector3(2.32,.224,2.32),CAT,true,"iron")
	for side in [-.94,.94]:
		var pos: Vector3 = c+Vector3.BACK*side
		bent(x,level,pos.z,ground(x,pos.z)-.26)
	for side in [-.84,.84]:
		var soil := ground(x+side,z)-.2
		var h := level-.52
		var a := Vector3(x+side,h,z-.94)
		var b := Vector3(x+side,soil,z+.94)
		var bars := ceili((h-soil)/3.4)
		for i in bars:
			var high := a.lerp(b,float(i)/bars)
			var low := a.lerp(b,float(i+1)/bars)
			high.z = z+(.94 if i%2 else -.94)
			low.z = z+(-.94 if i%2 else .94)
			brace(high,low,.137,RUST,false)


func edge_bar(a: Vector3, b: Vector3) -> void:
	slab(a+Vector3.UP*.47,Vector3(.082,1.06,.082),BEAM,true,"iron")
	slab(b+Vector3.UP*.47,Vector3(.082,1.06,.082),BEAM,true,"iron")
	brace(a+Vector3.UP*.97,b+Vector3.UP*.97,.087,FLAG)
	brace(a+Vector3.UP*.41,b+Vector3.UP*.41,.069,BEAM)


func fire_escape() -> void:
	# Keep the narrow original balcony portal open. The first flight
	# reaches the painted beam at the corner, above the office windows.
	const ELBOW := -16.61
	walkboard(Vector3(67.44,HOUSE+6.36,-147.13),Vector3(67.44,HOUSE+6.84,-146.03),1.8,false)
	walkboard(Vector3(67.44,HOUSE+6.84,-146.03),Vector3(67.44,ELBOW,-143.15),1.87)
	landing(67.44,ELBOW,-142.)
	edge_bar(Vector3(68.53,ELBOW,-143.04),Vector3(68.53,ELBOW,-140.91))
	edge_bar(Vector3(68.53,ELBOW,-140.91),Vector3(66.38,ELBOW,-140.91))
	walkboard(Vector3(66.29,ELBOW,-142.),Vector3(52.38,ROOF,-142.),2.)
	landing(51.23,ROOF,-142.)
	edge_bar(Vector3(50.15,ROOF,-143.05),Vector3(50.15,ROOF,-140.96))
	walkboard(Vector3(51.23,ROOF,-143.13),Vector3(51.23,ROOF-.02,-144.19),1.98,false)
	walkboard(Vector3(51.23,ROOF-.02,-144.19),Vector3(51.23,ROOF-.84,-146.61),1.98,false)


func wire_run() -> void:
	const BEND := -6.03
	walkboard(Vector3(51.23,ROOF,-140.85),Vector3(51.23,BEND,-131.95),2.05)
	landing(51.23,BEND,-130.8)
	edge_bar(Vector3(50.15,BEND,-129.72),Vector3(50.15,BEND,-131.85))
	edge_bar(Vector3(50.15,BEND,-129.72),Vector3(52.27,BEND,-129.72))
	walkboard(Vector3(52.38,BEND,-130.8),Vector3(65.95,PLATFORM,-130.8),2.05)
	walkboard(Vector3(65.95,PLATFORM,-130.8),Vector3(68.62,PLATFORM+.02,-130.8),2.05,false)
	bent(65.83,PLATFORM,-130.86,ground(65.83,-130.86)-.19)


func station_lane() -> void:
	var road := preload("res://archive/metroplex/street.gd").new()
	road.station_loop()
	road.pave(self)


# Service gantry down the south side of the suspended line. The narrow
# return leads to the shelter roof, safely outside the old camp boundary.
const HALF_STAGE := -15.97
const DOCK := -18.07
const STOOP := -22.64


func transfer() -> void:
	walkboard(Vector3(84.55,PLATFORM+.02,-116.43),Vector3(86.05,PLATFORM,-116.43),2.12,false)
	const REST := (PLATFORM+HALF_STAGE)*.5
	walkboard(Vector3(86.05,PLATFORM,-116.43),Vector3(100.02,REST,-116.43),2.14)
	landing(101.17,REST,-116.43)
	for z in [-117.46,-115.4]:
		edge_bar(Vector3(100.03,REST,z),Vector3(102.31,REST,z))
	walkboard(Vector3(102.32,REST,-116.43),Vector3(116.08,HALF_STAGE,-116.43),2.14)
	for section in [[86.05,100.02,PLATFORM,REST],[102.32,116.08,REST,HALF_STAGE]]:
		var x: float = (section[0]+section[1])*.5
		var level: float = (section[2]+section[3])*.5
		# Rotate the two supports across the walk, clear of the railway.
		var p := Vector3(x,level-.245,-116.43)
		slab(p,Vector3(.42,.23,2.31),BEAM,true,"iron")
		for d in [-.89,.89]:
			var z: float = p.z+d
			var soil := ground(x,z)-.22
			var h := level-soil-.33
			slab(Vector3(x,soil+h*.5,z),Vector3(.38,h,.38),RUST,true,"iron")
			slab(Vector3(x,soil+.33,z),Vector3(.84,.66,.84),CONCRETE)
		brace(p-Vector3(0,.7,.89),p+Vector3(0,-4.,.89),.168,BEAM)
	landing(117.23,HALF_STAGE,-116.43)
	edge_bar(Vector3(118.3,HALF_STAGE,-115.31),Vector3(118.3,HALF_STAGE,-117.51))
	edge_bar(Vector3(118.3,HALF_STAGE,-117.51),Vector3(116.13,HALF_STAGE,-117.51))
	walkboard(Vector3(117.23,HALF_STAGE,-115.3),Vector3(117.23,DOCK,-107.97),2.04)
	landing(117.23,DOCK,-106.82)
	edge_bar(Vector3(118.3,DOCK,-107.89),Vector3(118.3,DOCK,-105.72))
	walkboard(Vector3(116.08,DOCK,-106.82),Vector3(106.06,DOCK,-106.82),2.04)


func refuge() -> void:
	# Existing door lies 2.77 m left of the shelter's centre. Ground the
	# rear masonry, leave the concrete throat and the roof hatch clear.
	pad(101.,STOOP-.71,-106.8,12.48,8.76)
	item("hold",101.,STOOP-.733,-106.8)
	pad(100.98,STOOP,-101.48,12.4,2.12,BITUMEN)
	ramp(98.22,STOOP,-100.43,3.32,1.83,STOOP-ground(98.22,-98.6)+.063)
	fixture(Vector3(98.23,STOOP+2.46,-102.31),"f8c966")
	walkboard(Vector3(117.23,DOCK,-105.69),Vector3(117.23,DOCK-.81,-102.79),2.03)
	const TURN := DOCK-.81
	landing(117.23,TURN,-101.64)
	edge_bar(Vector3(118.3,TURN,-102.74),Vector3(118.3,TURN,-100.56))
	edge_bar(Vector3(118.3,TURN,-100.56),Vector3(116.14,TURN,-100.56))
	walkboard(Vector3(116.08,TURN,-101.64),Vector3(107.08,STOOP,-101.64),1.94)
	# Shelter threshold is visible from the descending service stair.
	slab(Vector3(101.73,STOOP+1.46,-102.61),Vector3(1.17,1.44,.09),BEAM,true,"iron")
	placard("shelter",Vector3(101.73,STOOP+1.46,-102.56),1.32)


func crew_sleepers() -> void:
	const FLOOR := HOUSE+9.625
	item("table",75.4,FLOOR,-151.36,180.)
	item("mug",74.84,FLOOR+.77,-151.2,17.,false)
	item("bedroll",69.88,FLOOR,-150.46,86.,false)
	item("case",67.15,FLOOR,-153.28,4.)
	item("box",68.04,FLOOR,-153.39)
	item("seat",74.57,FLOOR,-152.36,-32.)
	slab(Vector3(74.96,FLOOR+2.66,-151.36),Vector3(6.49,.16,.15),BEAM,true,"iron")
	fixture(Vector3(75.32,FLOOR+2.54,-151.36),"ffbb72")


# Admission stopped mid-shift. The clerk's machine faces the empty
# chair and loose carbon copies lead back to the stairs.
func register_desk() -> void:
	const LEVEL := HOUSE+3.469
	item("table",74.16,LEVEL,-152.88,180.)
	item("typewriter",74.28,LEVEL+.771,-152.85)
	item("bank_lamp",73.53,LEVEL+.771,-152.8,-18.,false)
	item("seat",74.32,LEVEL,-153.85,11.)
	item("file",77.23,HOUSE+3.49,-153.72)
	item("file",76.65,HOUSE+3.488,-153.73)
	item("papers",72.77,LEVEL+.012,-152.61,14.,false)
	# The original stair partition faces south. A lit counter marks the
	# turn toward the opening on its left.
	slab(Vector3(74.33,HALL+2.16,-154.371),Vector3(3.38,.47,.082),PETROL,true,"iron")
	lettering("NIGHT DESK",Vector3(74.33,HALL+2.16,-154.322),.242,MILK)
	placard("safety",Vector3(72.09,HALL+1.45,-154.401),1.12)
	fixture(Vector3(74.42,HALL+2.86,-152.67),"ffd196")
	item("box",76.86,HOUSE+3.49,-152.73,-3.)
	item("box",76.03,HOUSE+3.48,-153.07,5.)


func isolation() -> void:
	# The last arrival slept downstairs. The stretcher can't turn up the stair.
	const LEVEL := HOUSE+3.41
	item("patient_cot",66.87,LEVEL,-155.3)
	item("locker",66.23,LEVEL,-152.8,90.)
	item("box",67.97,HOUSE+3.42,-155.92,6.)
	item("bottled_water",67.97,HOUSE+3.701,-155.97,137.,false)
	placard("medical",Vector3(67.06,HALL+1.94,-156.544),1.08)
	slab(Vector3(68.87,HALL+2.89,-154.55),Vector3(.09,.13,4.42),BEAM,true,"iron")
	slab(Vector3(67.33,HALL+2.89,-152.34),Vector3(3.12,.13,.09),BEAM,true,"iron")
	# Short rail and one remaining screen between reception and the cot.
	slab(Vector3(68.43,HALL+1.74,-152.34),Vector3(1.34,2.16,.066),PETROL,true,"iron")


func overnight() -> void:
	const SECOND := HOUSE+6.537
	item("bed",67.23,SECOND,-155.92)
	item("case",66.72,SECOND,-154.15,90.)
	item("papers",70.39,SECOND+.01,-153.19,-33.,false)
	# Give the stairs priority over the unlit side room.
	fixture(Vector3(70.56,SECOND+2.91,-153.45),"ffb661")
	fixture(Vector3(76.85,SECOND+2.85,-152.68),"ffbc6a")
	# Read straight through the surviving doorway as the player crosses.
	slab(Vector3(65.85,SECOND+1.52,-150.71),Vector3(.14,.46,2.64),BRICK,true,"iron")
	lettering("←   SIGNAL WALK",Vector3(65.931,SECOND+1.52,-150.71),.209,MILK,90.)
	# Last meal under the sloping eaves.
	placard("supper",Vector3(75.65,HOUSE+11.05,-149.329),1.04,180.)


func lane_markers() -> void:
	item("lamp",75.91,HALL-.014,-143.72,180.)
	item("case",76.93,HALL-.014,-144.47,89.)
	item("case",77.32,HALL-.014,-143.26,90.)
	item("lamp",46.73,-20.693,-141.62,180.)
	item("phone",47.71,-20.693,-141.31,180.)
	item("jersey",49.26,-20.693,-141.45,2.)
	item("cone",48.15,-20.693,-141.19)
	item("cone",48.47,-20.693,-140.98)


# A paired amber rail marks the service walk past the blind side of
# the signal house. Both bridge heads stay open in either direction.
func parapet() -> void:
	for side in [-131.74,-115.23]:
		for i in 6:
			var start := Vector3(68.45+i*2.93,PLATFORM,side)
			edge_bar(start,start+Vector3.RIGHT*2.93)
	for i in 5:
		var start := Vector3(86.03,PLATFORM,-131.74+i*2.84)
		edge_bar(start,start+Vector3.BACK*2.84)
	for i in 6:
		var start := Vector3(68.45,PLATFORM,-115.23-i*2.41)
		edge_bar(start,start+Vector3.FORWARD*2.41)
	# The turn is visible above the walk even from the north landing.
	slab(Vector3(85.87,PLATFORM+1.52,-131.54),Vector3(.14,3.04,.14),RUST,true,"iron")
	slab(Vector3(85.87,PLATFORM+2.4,-130.77),Vector3(.13,.78,1.92),PETROL,true,"iron")
	lettering("EXIT   →",Vector3(85.798,PLATFORM+2.4,-130.77),.276,MILK,-90.)
	trim(Vector3(85.87,PLATFORM+3.08,-131.54),Vector3(.18,.32,.18),AMBER,"lamp")


# The foyer was used for roll call. A single blanket beyond the bend
# belonged to the operator still listening to a dead line.
func roll_call() -> void:
	item("table",100.88,STOOP+.029,-105.99,180.)
	item("terminal",100.42,STOOP+.8,-106.,172.)
	item("mug",101.38,STOOP+.8,-105.9,-5.,false)
	item("papers",101.03,STOOP+.01,-104.57,28.,false)
	item("seat",100.24,STOOP,-105.09,-159.)
	item("bench",102.43,STOOP,-103.73,180.)
	item("locker",97.65,STOOP,-106.14)
	item("bedroll",104.44,STOOP,-108.61,7.,false)
	item("box",103.43,STOOP,-107.32)
	item("mug",103.43,STOOP+.279,-107.29,33.,false)
	slab(Vector3(100.81,STOOP+1.82,-106.649),Vector3(3.21,.49,.082),BRICK,true,"iron")
	lettering("SHELTER   06",Vector3(100.81,STOOP+1.82,-106.599),.246,MILK)
	for x in [100.2,101.39]:
		trim(Vector3(x,STOOP+3.66,-105.81),Vector3(.036,1.987,.036),BEAM,"iron")
	fixture(Vector3(100.79,STOOP+2.66,-105.81),"ffbd75")


# Last three shops before the street turns under the suspended line.
# The dispensary van stopped at the kerb cut. Its loose freight matches
# the water left by the stretcher inside the crew rooms.
func dispensing_row() -> void:
	const WALK := -21.58
	item("barber",82.41,WALK-3.1,-144.52,-90.)
	item("pharmacy",90.46,WALK-3.21,-146.37,-90.)
	sidewalk(95.18,-140.97,WALK,2,0.)
	pad(80.53,WALK-.025,-140.99,2.2,2.15)
	ramp(83.44,WALK-.022,-139.9,2.24,1.96,WALK-ground(83.44,-137.94)+.088)
	item("refuse",91.14,WALK-.063,-140.94,178.,false)
	item("lamp",94.68,WALK-.014,-140.4,180.)
	item("no_parking",86.36,WALK-.03,-140.06,180.)
	# A service alley separates the two chamfered corners.
	const ALLEY := -21.98
	pad(99.32,ALLEY,-145.6,8.24,9.64,BITUMEN)
	ramp(99.33,ALLEY,-140.78,7.74,2.67,ALLEY-ground(99.33,-138.11)+.08)
	item("delivery",100.59,ALLEY,-144.31,-13.)
	item("box",96.32,ALLEY,-141.93,31.)
	item("box",96.87,ALLEY,-142.56,4.)
	item("bottled_water",96.88,ALLEY+.28,-142.61,-27.,false)
	item("bakery",111.36,-22.22-3.04,-149.12)
	sidewalk(117.19,-140.23,-22.22,2,0.)
	item("stop",116.72,-22.262,-139.41,-122.)
	ramp(111.82,-22.23,-139.14,3.08,1.49,-22.22-ground(111.82,-137.65)+.094)
