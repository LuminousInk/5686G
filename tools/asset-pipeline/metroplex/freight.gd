extends "res://archive/metroplex/district.gd"

# The freight shed is a repurposed glass house. The western pair of doors
# line up with the red car. Stripped bodies enter from the rear apron.
const RECEIVING := -11.207
const STEEL := "495245"
const OXIDE := "842e23"


func glasshouse() -> void:
	const FLOOR := RECEIVING
	# Four central posts extend 1.254 m below the bottom wall rail.
	pad(29.,FLOOR,-50.37,16.21,21.25,"716552")
	item("glass",29.,FLOOR-1.261,-50.34)
	pad(29.,FLOOR,-38.54,16.21,2.45,BITUMEN)
	pad(29.,FLOOR,-62.12,16.21,2.24,BITUMEN)
	walkboard(Vector3(34.,FLOOR,-63.19),Vector3(34.,ground(34.,-66.98)-.05,-66.98),2.34,false)
	# The gable and the lifting hooks above the two doorways are visible
	# through the freight car from the market street.
	slab(Vector3(29.,FLOOR+3.23,-40.06),Vector3(8.06,.86,.15),OXIDE,true,"iron")
	lettering("H A R K I N S   •   F R E I G H T",Vector3(29.,FLOOR+3.24,-39.978),.346,MILK)
	for x in [24.,34.]:
		trim(Vector3(x,FLOOR+2.28,-40.1),Vector3(1.68,.13,.13),AMBER,"iron")
	trim(Vector3(29.,FLOOR+2.86,-39.965),Vector3(8.14,.035,.07),"f89c3d","lamp")


func reclaim() -> void:
	const FLOOR := RECEIVING
	# A stripped body occupies the middle bay. The missing seats and
	# the old press are at the inspection end, where the glass is intact.
	item("metal",29.03,FLOOR,-50.27,90.)
	item("wreck_seat",31.18,FLOOR,-49.64,64.)
	item("wreck_seat",31.37,FLOOR,-48.43,49.)
	item("vise",26.91,FLOOR,-53.04,82.)
	item("stool",26.08,FLOOR,-52.86,22.)
	item("red_cabinet",22.04,FLOOR,-50.45,-90.)
	item("vise",22.11,FLOOR,-44.31,90.)
	item("spare_fan",22.07,FLOOR+.87,-44.44,-96.)
	item("stool",22.99,FLOOR,-44.45,53.)
	item("worktop",29.,FLOOR,-55.32,90.)
	item("daily",28.65,FLOOR+.925,-55.33,-6.,false)
	item("bale",30.68,FLOOR,-55.28,3.)
	# Suspended work lights under one pair of the old roof beams.
	for z in [-46.99,-53.68]:
		slab(Vector3(29.,FLOOR+3.48,z),Vector3(7.,.17,.15),STEEL,true,"iron")
		for x in [28.42,29.59]:
			trim(Vector3(x,FLOOR+3.23,z),Vector3(.036,.52,.036),BEAM,"iron")
		fixture(Vector3(29.,FLOOR+2.97,z),"ffd287")


func bonded_store() -> void:
	const FLOOR := RECEIVING
	# The loud end is for sorting. The long cases leave the east doors.
	item("long_crate",35.72,FLOOR,-43.11,4.)
	item("bale",35.72,FLOOR,-45.01)
	item("parts",35.45,FLOOR,-49.46,90.)
	item("case",35.72,FLOOR,-51.9)
	item("case",35.68,FLOOR,-53.61)
	item("long_crate",35.51,FLOOR,-55.68,-13.)
	item("shipping",28.96,FLOOR,-58.71,90.)
	item("bale",26.18,FLOOR,-44.82)
	item("bale",26.15,FLOOR,-43.56)
	item("long_crate",27.93,FLOOR,-43.61,90.)
	item("case",22.83,FLOOR,-57.81,8.)


# The riveted threshold is independent of the shop aperture. Keep a
# clear path through the two opposing doors in each car.
func weigh_in() -> void:
	const FLOOR := RECEIVING
	for center in [24.,52.552]:
		var title := " W A Y B I L L S " if center<30. else " C O L L E C T "
		for x in [center-1.77,center+1.77]:
			slab(Vector3(x,FLOOR+1.72,-30.27),Vector3(.145,3.44,.145),BEAM,true,"iron")
			trim(Vector3(x,FLOOR+.58,-30.27),Vector3(.15,.26,.15),AMBER,"iron")
		slab(Vector3(center,FLOOR+2.94,-30.17),Vector3(4.58,.66,.145),STEEL,true,"iron")
		lettering(title,Vector3(center,FLOOR+2.94,-30.091),.275,MILK)
		trim(Vector3(center,FLOOR+3.23,-30.06),Vector3(4.54,.063,.08),AMBER,"lamp")
	item("long_crate",33.49,FLOOR,-27.49,86.)
	item("bale",35.48,FLOOR,-27.5,-5.)
	item("parts",42.7,FLOOR,-28.95)
	item("case",45.19,FLOOR,-29.53,85.)
	item("daily_roll",45.04,FLOOR+.822,-29.46,17.,false)
