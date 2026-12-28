class_name RoadHit
extends RefCounted

# Two cars seen from above as turned boxes. Returns how deep they overlap and which way to part them.
static func meet(at: Vector3, yaw: float, half: Vector2, other: Vector3, turn: float, size: Vector2) -> Dictionary:
	var gap := Vector2(other.x-at.x,other.z-at.z)
	if gap.length_squared()>pow(half.length()+size.length(),2):
		return {}
	var ax := Vector2(cos(yaw),-sin(yaw))
	var az := Vector2(sin(yaw),cos(yaw))
	var bx := Vector2(cos(turn),-sin(turn))
	var bz := Vector2(sin(turn),cos(turn))
	var least := INF
	var way := Vector2.ZERO
	for axis: Vector2 in [ax,az,bx,bz]:
		var reach := absf(ax.dot(axis))*half.x+absf(az.dot(axis))*half.y+absf(bx.dot(axis))*size.x+absf(bz.dot(axis))*size.y
		var apart := gap.dot(axis)
		var over := reach-absf(apart)
		if over<=0:
			return {}
		if over<least:
			least = over
			way = axis*(1.0 if apart>=0 else -1.0)
	# Touching point: the middle of the overlap, near enough for spin.
	var reach_a := Vector2(clampf(gap.dot(ax),-half.x,half.x),clampf(gap.dot(az),-half.y,half.y))
	var point := Vector2(at.x,at.z)+ax*reach_a.x+az*reach_a.y
	return {"depth":least,"way":Vector3(way.x,0,way.y),"point":Vector3(point.x,(at.y+other.y)*.5+.7,point.y)}


# Share a blow by weight. Returns the change in velocity of the second body and how hard they closed.
static func bounce(first: Vector3, weight: float, second: Vector3, load: float, way: Vector3, spring := .35) -> Array:
	var closing := (first-second).dot(way)
	if closing<=0:
		return [Vector3.ZERO,0.0,0.0]
	var push := (1+spring)*closing/(1/weight+1/load)
	return [way*push/load,closing,push]
