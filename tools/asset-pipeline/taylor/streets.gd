extends RefCounted

# The paint is a thin, non-colliding surface on the existing Terrain3D.
# Each strip ends at its neighbour's edge, including the two existing
# forecourt aprons. The narrow ridge path stays between rail and loading bays.
static func build(site: Marker3D, pavement: Script) -> void:
	var lane = pavement.new(site,"wattz")
	lane.paint([[116,14],[119,20],[119,119],[111,119],[111,23]],"786f63")
	lane.rect(65,69.5,46,7,"837767")
	lane.rect(63.5,49.5,47.5,3,"968067")
	lane.rect(63.5,52.5,3,17,"968067")
	lane.rect(63.5,69.5,1.5,7,"968067")
	lane.rect(63.5,76.5,3,14.5,"968067")
	# Discontinuous tyre marks stop at the co-op, not on the SH-130 shoulder.
	for x in [64.05,65.79]:
		for z in [54.,61.,78.,85.]:
			lane.rect(x,z,.19,4.7,"715f4b",.029)
	# Sidewalk stubs to the shift cottages and the two bunk-house doors.
	for x in [77.,90.,103.]:
		lane.rect(x-.65,67,1.3,2.5,"aa9881")
		lane.rect(x-.65,76.5,1.3,2.5,"aa9881")
	for z in [97.,111.]:
		lane.rect(108,z-.65,3,1.3,"aa9881")
	# Crosswalk from the store counter to the overnight queue.
	for i in 6:
		lane.rect(111.55+1.26*i,44,.52,2.1,"cdb983",.031)
	lane.paint([[77.1,5.61],[77.1,-2.56],[83.1,-5.56],[83.1,-107.1],
		[53,-107.1],[53,-108.9],[84.9,-108.9],[84.9,-4.44],[78.9,-1.44],
		[78.9,5.47]],"977e5c")
	for x in [54.,74.]:
		lane.rect(x-.78,-113,1.56,4.1,"b2a08a")
	lane.publish()
	site.get_node("Apron").name = "TaylorStreets"
