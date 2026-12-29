extends "res://archive/metroplex/union.gd"

# The south ridge is still high enough to board the old express lane.
# It follows the west shoulder, crosses the freight spur, then breaks
# towards the river. The higher cross-town span failed at the crater.
const LOWER := -11.53
const UPPER := -4.45
const LINE := -43.5
const CROSS := -48.5


func schedule() -> void:
	begin("dealey")
	stream.steps.append(approach)
	stream.steps.append(crosstown)
	stream.steps.append(evacuation)
	stream.steps.append(terminal)
	stream.steps.append(dispatch)
	stream.steps.append(escape)
	stream.steps.append(coach_counter)
	stream.steps.append(ticket_row)
	stream.steps.append(hotel)
	stream.steps.append(bays)
	stream.steps.append(loop_road)
	stream.steps.append(boards)
	stream.steps.append(rail)
	stream.steps.append(rail_west)
	stream.steps.append(rail_east)
	stream.steps.append(repair_yard)
	stream.steps.append(stores)
	stream.steps.append(quarters)
	stream.steps.append(fire_escape)
	stream.steps.append(wire_run)
	stream.steps.append(station_lane)
	stream.steps.append(transfer)
	stream.steps.append(refuge)
	stream.steps.append(crew_sleepers)
	stream.steps.append(register_desk)
	stream.steps.append(overnight)
	stream.steps.append(isolation)
	stream.steps.append(lane_markers)
	stream.steps.append(parapet)
	stream.steps.append(roll_call)
	stream.steps.append(dispensing_row)
	stream.steps.append(freight_court)


func approach() -> void:
	viaduct(LINE,LOWER,111,90.,26,[5,8,11,16,20,24])
	turn(Vector3(LINE,LOWER,111-25.5*7.783),90.)
	# The last stretch swaps from the exposed truss to the ridge.
	pad(LINE,LOWER,117.6,6.2,5.65,BITUMEN)
	ramp(LINE,LOWER,120.4,6.2,5.6,LOWER-ground(LINE,126)+.12)
	for side in [-1.,1.]:
		item("jersey",LINE+2.46*side,LOWER,118.3,90.)
		item("cone",LINE+2.25*side,LOWER,116.2)


func crosstown() -> void:
	viaduct(-121.,UPPER,CROSS,0.,24,[0,4,8,12,14,18,21,23])
	broken_span(Vector3(-121+23.5*7.783,UPPER,CROSS),0.)
	turn(Vector3(-121-3.891,UPPER,CROSS),180.)


func evacuation() -> void:
	# Evacuation vehicles died nose to tail. Leave the other lane clear.
	item("coupe",LINE+1.44,LOWER+.003,65.,-3.)
	item("van",LINE+1.42,LOWER+.003,73.,1.)
	item("cone",LINE+1.1,LOWER+.003,58.)
	item("cone",LINE+.58,LOWER+.003,59.05)
	item("sedan",38.,UPPER+.003,CROSS+1.43,89.)
	item("patrol",28.,UPPER+.003,CROSS+1.48,92.)
	item("case",40.,UPPER+.002,CROSS-1.32,-15.)


const LOBBY := -24.43
const OPS := LOBBY+2.586


func terminal() -> void:
	item("blast",-63.,LOBBY-3.284,-20.)
	pad(-63.5,LOBBY,-12.68,10.5,2.2)
	ramp(-61.,LOBBY,-11.59,3.1,4.5,.51)
	pad(-55.,-24.81,-17.5,7.9,14.5,BITUMEN)
	item("coach",-53.54,-24.81,-17.33,90.)
	item("cone",-54.3,-24.81,-11.84)
	item("cone",-52.9,-24.81,-12.45)
	item("soda",-67.68,LOBBY,-13.07,180.)
	# The departure board faces the inbound road. The ticket booth and
	# luggage counter are still recognizable from the queue.
	slab(Vector3(-63.52,LOBBY+2.65,-12.6),Vector3(9.6,.21,2.42),PETROL)
	for x in [-67.82,-59.26]:
		slab(Vector3(x,LOBBY+1.3,-11.78),Vector3(.14,2.6,.14),RUST)
	slab(Vector3(-63.52,LOBBY+3.02,-11.42),Vector3(9.6,.94,.19),PETROL)
	trim(Vector3(-63.52,LOBBY+2.61,-11.31),Vector3(9.6,.07,.05),AMBER)
	lettering("T R I N I T Y    •    C O A C H",Vector3(-63.52,LOBBY+3.07,-11.311),.437,MILK)
	fixture(Vector3(-61.,LOBBY+2.48,-12.7),"ffcd75")
	item("case",-66.42,LOBBY,-12.64,-8.)
	item("papers",-61.,LOBBY+.008,-17.45,35.,false)


func dispatch() -> void:
	item("table",-63.86,OPS,-18.42,180.)
	item("terminal",-64.32,OPS+.771,-18.47,173.)
	item("file",-67.32,OPS,-18.95,90.)
	fixture(Vector3(-64.,OPS+3.112,-18.62),"f9db87")


func on_landmark(id: String, part: Node3D) -> void:
	if id==area and part.get_meta("instance_id","")=="dealey_union_supper":
		recovery(part,Vector3(75.52,HOUSE+9.625+.771,-151.35),"beans","LS-4E15390A0F")
	if id==area and part.get_meta("instance_id","")=="dealey_last_coach_radio":
		recovery(part,Vector3(-63.36,OPS+.771,-18.28),"radio","LS-BC44130B59")


func escape() -> void:
	# Spliced onto the broken sill. Take the narrow run across the bus,
	# then follow the maintenance scaffold north to the surviving lane.
	const EXIT := -21.63
	const TURN := -16.82
	const HIGH := LOWER+.48
	walkboard(Vector3(-60.78,OPS,EXIT),Vector3(-58.55,OPS+.91,EXIT),1.61,false)
	walkboard(Vector3(-58.55,OPS+.91,EXIT),Vector3(-51.,TURN,EXIT),1.61)
	slab(Vector3(-50.,TURN-.075,EXIT),Vector3(2.03,.15,2.02),"c4b99d",true,"iron")
	bent(-50.,TURN,EXIT,ground(-50.,EXIT)-.22)
	walkboard(Vector3(-50.,TURN,EXIT-1.),Vector3(-50.,HIGH,-34.6),1.91)
	var mid_z := (EXIT-1.-34.6)*.5
	bent(-50.,(TURN+HIGH)*.5,mid_z,ground(-50.,mid_z)-.23)
	bent(-50.,HIGH,-35.6,ground(-50.,-35.6)-.22)
	slab(Vector3(-50.,HIGH-.075,-35.6),Vector3(2.03,.15,2.02),"c4b99d",true,"iron")
	walkboard(Vector3(-49.,HIGH,-35.6),Vector3(-46.28,HIGH,-35.6),1.95)
	walkboard(Vector3(-46.28,HIGH,-35.6),Vector3(-44.99,LOWER,-35.6),1.95,false)
	for p in [Vector3(-50.,TURN,EXIT+.95),Vector3(-50.,HIGH,-36.55)]:
		slab(p+Vector3.UP*.97,Vector3(2.01,.09,.09),AMBER,true,"iron")
		for k in [-.94,.94]:
			trim(p+Vector3(k,.46,0),Vector3(.099,1.1,.099),BEAM,"iron")


func coach_counter() -> void:
	const TOP := LOBBY+.798
	item("mug",-64.98,TOP,-18.46,46.,false)
	item("box",-66.,TOP,-18.51,4.)
	slab(Vector3(-65.4,LOBBY+1.49,-18.52),Vector3(2.42,.57,.12),PETROL)
	for x in [-66.43,-64.42]:
		trim(Vector3(x,LOBBY+1.,-18.52),Vector3(.058,.43,.058),BEAM,"iron")
	lettering("ALL RUNS FULL",Vector3(-65.4,LOBBY+1.5,-18.448),.179,MILK)
	fixture(Vector3(-65.48,LOBBY+2.36,-17.56),"ffc980")
	# The dispatcher slept here long after the last road closure.
	item("seat",-65.28,OPS,-17.7,-141.)
	item("bedroll",-60.29,OPS,-15.53,7.,false)
	item("box",-67.22,OPS,-17.77,15.)
	item("papers",-62.04,OPS+.014,-16.27,-24.,false)
	item("mug",-63.88,OPS+.771,-18.18,9.,false)
	# Keep the northbound exit visible across the broken floor.
	slab(Vector3(-60.12,OPS+.75,-19.69),Vector3(.13,.54,1.29),PETROL)
	lettering("←   35",Vector3(-60.2,OPS+.75,-19.69),.31,AMBER,-90.)
	slab(Vector3(-60.12,OPS+.26,-19.69),Vector3(.091,.52,.091),BEAM,true,"iron")


func ticket_row() -> void:
	# The westbound ticket hall adjoins three older masonry stores.
	# Most of the ordinary upstairs windows have been boarded.
	item("flats",-74.43,-24.12-2.99,-17.21,-90.)
	item("bank",-86.65,-23.88-3.29,-17.73,-90.)
	item("deli",-99.82,-23.88-3.29,-17.66,-90.)
	sidewalk(-68.76,-12.63,-24.12,2,0.)
	sidewalk(-82.33,-12.63,-23.88,4,0.)
	item("phone",-71.,-24.14,-12.74,178.)
	item("lamp",-81.17,-24.16,-11.47,180.)
	item("refuse",-93.35,-23.98,-11.83,2.,false)
	item("no_parking",-101.,-24.02,-11.67,180.)
	item("split",-90.12,-24.18,-10.33,186.)
	item("coupe",-88.31,-24.011,-9.28,89.)
	item("debris",-87.,-24.02,-8.39,11.,false)


func hotel() -> void:
	# Chamfered corner faces the alley and the coach forecourt.
	item("hotel",-119.92,-24.06-3.14,-23.62)
	sidewalk(-111.61,-12.43,-24.06,2,0.)
	pad(-110.38,-24.31,-18.84,2.25,10.48)
	item("corner",-110.49,-24.29,-12.43,180.)
	for z in [-16.91,-20.31,-23.71]:
		item("half",-110.37,-24.33,z,90.)
	# The blade faces the new frontage road above the hotel corner.
	for y in [-17.15,-15.74]:
		slab(Vector3(-121.7,y,-14.62),Vector3(.14,.19,4.8),BEAM,true,"iron")
	item("hotelblade",-121.7,-19.57,-12.01)



func bays() -> void:
	# Lay-by back to street grade, screened from the second bus bay.
	preload("res://archive/metroplex/street.gd").new().layby(self)
	pad(-71.63,-23.42,.86,8.,4.2)
	item("shelter",-71.8,-23.42,1.15)
	item("lamp",-74.62,-23.42,.1)
	item("case",-68.8,-23.42,.79,19.)
	item("jersey",-50.02,ground(-50.,-11.91)-.056,-11.91,82.)
	item("jersey",-49.7,ground(-49.7,-9.9)-.061,-9.9,89.)


func loop_road() -> void:
	var road := preload("res://archive/metroplex/street.gd").new()
	road.crossing = true
	road.line(Vector2(-6.5,-4.43),Vector2(-129.,-4.43))
	road.turn(Vector2(-129.,9.57),14.,-PI*.5,-PI)
	road.line(Vector2(-143.,9.57),Vector2(-143.,67.))
	road.pave(self)


func boards() -> void:
	# The old travel agent now directs people to the only open door.
	for x in [-66.7,-64.2]:
		slab(Vector3(x,LOBBY+7.1,-14.36),Vector3(.14,2.58,.16),BEAM,true,"iron")
		brace(Vector3(x,LOBBY+7.1,-14.36),Vector3(x,LOBBY+5.88,-15.85),.088,RUST)
	item("travel",-65.45,LOBBY+6.18,-14.)
	placard("soda",Vector3(-64.46,LOBBY+1.37,-13.76),1.52)
	placard("shelter",Vector3(-62.94,LOBBY+1.41,-13.76),.61)
	# Bracing under the walkway remains above the loading lane.
	for x in [-50.84,-49.16]:
		brace(Vector3(x,-21.,-21.66),Vector3(x,-14.63,-28.62),.18,RUST)
		brace(Vector3(x,-20.,-28.62),Vector3(x,-12.,-35.61),.18,RUST)
		brace(Vector3(x,-14.63,-28.62),Vector3(x,-20.,-35.61),.13,BEAM)


func freight_court() -> void:
	# The narrow passage beside the truck leads behind the dispensary
	# to a printing house. Leave both ends of the cross alley open.
	const Y := -21.43
	item("flats",85.94,-21.01-2.99,-163.26,-90.)
	item("bank",98.09,Y-3.29,-163.48,-90.)
	sidewalk(104.62,-157.58,Y,2,0.)
	ramp(99.13,Y-.012,-156.5,3.55,3.21,Y-ground(99.13,-153.29)+.067)
	item("lamp",92.52,Y-.021,-156.99,180.)
	item("papers",99.14,Y+.028,-157.65,-30.,false)
	item("refuse",95.58,Y-.041,-157.47,13.,false)
	item("box",102.63,Y-.018,-157.73,7.)
	item("box",103.31,Y-.018,-157.68,-12.)
	item("box",103.3,Y+.26,-157.7,8.)
	# Boarded front faces the yard. The road behind is kept clear.
	slab(Vector3(98.31,Y+3.1,-158.04),Vector3(6.86,.71,.22),BEAM,true,"iron")
	lettering("M O R N I N G   •   P R E S S",Vector3(98.31,Y+3.1,-157.913),.294,MILK)
	for x in [95.53,100.88]:
		brace(Vector3(x,Y+3.47,-158.79),Vector3(x,Y+3.03,-158.14),.087,RUST)
	# The corner and the service cut are visible through the station truss.
	item("office",125.44,-22.64-3.2,-150.59)
	item("hotel",141.99,-23.72-3.14,-151.46,-90.)
	pad(125.44,-22.71,-142.33,9.77,2.59)
	ramp(125.45,-22.73,-141.05,3.78,4.07,-22.71-ground(125.45,-136.98)+.042)
	item("debris",122.13,-22.711,-142.24,-5.,false)
	item("lamp",128.69,-22.72,-141.35,180.)
	item("split",130.76,ground(130.76,-140.08)-.16,-140.08,-23.)
