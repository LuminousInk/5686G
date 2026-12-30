class_name TestSpots
extends RefCounted

# Where the checks build. The plots of the moved yard stand on the old spots by the turntable, so there the same
# arrangement is laid out a little further along the east lane.
const ALONG := Vector3(9,0,4)


static func moved(game) -> bool:
	return game.plots.plan.yard.entries[0].has("end")


static func of(game, at: Vector3) -> Vector3:
	return at+ALONG if moved(game) else at


# The generators that feed the three lane turrets.
static func sources(game) -> Array:
	return [Vector3(20,0,9),Vector3(-19,0,13),Vector3(9,0,24)] if moved(game) else [Vector3(11,0,5),Vector3(-11,0,5),Vector3(-5,0,14)]
