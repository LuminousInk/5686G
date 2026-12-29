extends "res://archive/metroplex/district.gd"

# The hanging train died trying to clear the freeway. Its native station
# is 68 m east of the model pivot. Two widely spaced portals straddle I-35.
const RAIL := -21.43
const RIGHT_OF_WAY := -123.5


func rail() -> void:
	pad(76.14,RAIL,RIGHT_OF_WAY,14.2,14.36)
	item("railhub",8.,RAIL,RIGHT_OF_WAY)
	# Last checkpoint outside the iron rampart. Leave the full freeway clear.
	pad(44.,-21.12,-107.4,12.,8.5,BITUMEN)
	item("apc",43.3,-21.12,-107.3,72.)
	item("jersey",39.4,-21.12,-104.37,-4.)
	item("jersey",41.03,-21.12,-104.26,2.)
	item("cone",47.62,-21.12,-107.)
	item("cone",46.82,-21.12,-104.76)
	slab(Vector3(39.18,-19.75,-104.72),Vector3(.085,2.74,.085),BEAM,true,"iron")
	slab(Vector3(39.18,-18.93,-104.82),Vector3(1.38,1.12,.13),BEAM,true,"iron")
	placard("hazard",Vector3(39.18,-18.93,-104.887),1.,180.)
	for x in [70.,82.]:
		item("jersey",x,RAIL,-116.89)
	trim(Vector3(76.14,RAIL-.22,-116.31),Vector3(14.1,.11,.07),RUST,"iron")


func rail_west() -> void:
	for x in [-144.,-114.,-84.,-54.,-25.,-1.]:
		portal(x)


func rail_east() -> void:
	for x in [32.,57.,96.,127.,161.]:
		portal(x)


func portal(x: float) -> void:
	# The side beams land on shoes at 12.54. Keep the open bay under the
	# hanging car clear across its full width, including the door edges.
	for sign_z in [-1.,1.]:
		var z: float = RIGHT_OF_WAY+sign_z*4.31
		var y := ground(x,z)
		var crown := RAIL+13.42
		pad(x,y+.35,z,1.86,2.18)
		slab(Vector3(x,(crown+y)*.5,z),Vector3(1.17,crown-y,1.13),"827665")
		slab(Vector3(x,RAIL+12.27,z-.61*sign_z),Vector3(1.47,.56,2.36),BEAM,true,"iron")
		brace(Vector3(x,crown-3.4,z),Vector3(x,crown-1.17,z-1.52*sign_z),.44,RUST)
		trim(Vector3(x,y+.94,z),Vector3(1.19,.32,1.16),RUST,"iron")


# Sam’s stayed open to keep the last convoy moving. The working bay is
# opposite the coach row. A stripped van occupies the carport.
# A burnt coupe marks the end of the queue. Pass between the pumps to reach the tools.
const APRON := -22.965
const GARAGE := -22.815


func repair_yard() -> void:
	pad(-105.,APRON,8.11,24.,10.24,"645f55")
	pad(-105.,APRON,17.48,23.98,8.49,BITUMEN)
	item("canopy",-104.,APRON-.105,7.38)
	item("pumps",-104.,GARAGE-.31,17.49)
	item("carport",-114.21,APRON,17.89,180.)
	# Ease the pavement down on the west. Each wheel path meets the
	# shoulder. The east entrance also accommodates a vehicle.
	for x in [-112.,-104.,-96.]:
		var dy := APRON-ground(x,-.25)-.013
		var basis := Basis(Vector3.RIGHT,-atan2(dy,3.27))
		var size := Vector3(8.,.32,Vector2(3.27,dy).length())
		slab(Vector3(x,APRON-dy*.5,1.37)-basis.y*.16,size,"71695d",true,"stone",basis)
	# The two concrete pump islands in this canopy are not symmetrical.
	for x in [-107.88,-100.55]:
		item("pump",x,APRON+.206,6.17,-136.)
		item("pump",x,APRON+.206,7.39,44.)
	for x in [-105.5,-102.5]:
		slab(Vector3(x,APRON+4.24,3.66),Vector3(.142,1.97,.14),BEAM,true,"iron")
		brace(Vector3(x,APRON+3.87,3.65),Vector3(x,APRON+4.15,2.18),.112,BEAM)
	item("autoparts",-104.,APRON+3.12,1.97,180.)
	fixture(Vector3(-104.,APRON+4.06,6.34),"ffdf9c")
	placard("motor",Vector3(-100.97,GARAGE+1.43,14.706),1.022,180.)
	item("cone",-112.24,APRON,4.68)
	item("cone",-111.3,APRON,5.42)
	item("sedan",-112.36,APRON,9.64,173.)
	item("fuel",-110.63,APRON,9.03,37.)
	item("jersey",-96.48,APRON,5.42,87.)
	item("jersey",-96.35,APRON,7.29,89.)


func stores() -> void:
	# Original service pit falls away by eight centimetres at its lip.
	item("bench",-108.15,GARAGE,20.22)
	item("locker",-108.98,GARAGE,18.32,-90.)
	item("case",-106.67,GARAGE,20.31)
	fixture(Vector3(-107.6,GARAGE+2.63,19.95),"ffce88")
	item("delivery",-114.29,APRON,17.63,2.)
	item("parts_car",-91.33,ground(-91.33,14.77)-.16,14.77,28.)
	item("parts",-115.42,APRON,12.54,90.)
	for i in 3:
		item("chain",-96.25,APRON,11.2+2.9*i,90.)
		brush(area,-95.74,12.2+i*2.82,.43+.19*i)
