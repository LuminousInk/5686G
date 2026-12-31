class_name Cover
extends RefCounted

# Looks for a spot where something solid stands between a body and the player's gun, a few tries a tick.
const TRIES := 6
const ENOUGH := 48
var brain
var best := Vector3.INF
var score := INF
var tried := 0
var want := 10.0


func _init(owner) -> void:
	brain = owner


# True when the search is over; best is INF when there is nothing.
func search(from: Vector3, wide: float, away := false) -> bool:
	var body: CharacterBody3D = brain.actor
	for i in TRIES:
		tried += 1
		var angle := tried*2.39996
		var at := body.position+Vector3(cos(angle),0,sin(angle))*lerpf(1.5,wide,fmod(tried*.37,1.0))
		var gap := at.distance_to(from)
		var mine := body.position.distance_to(from)
		# Cover is for going forward, unless the point is to get away.
		if gap<5 or (gap<mine if away else gap>mine+1.5):
			continue
		if not hides(at,from):
			continue
		if crowded(at):
			continue
		var cost := at.distance_to(body.position)+absf(gap-want)*1.2
		if cost<score:
			var path: PackedVector3Array = brain.squad.host.route_between(body.position,at)
			if path.size()>1 and path[-1].distance_to(at)<.8 and hides(Vector3(path[-1].x,at.y,path[-1].z),from) and length(path)<wide*2:
				score = cost
				best = path[-1]
	# Another actor can claim an earlier candidate during the eight ticks
	# of a search. Check the actual route endpoint again before committing.
	if tried>=ENOUGH and best.is_finite() and crowded(best):
		best = Vector3.INF
	return tried>=ENOUGH


# Chest and head both behind something close by.
func hides(at: Vector3, from: Vector3) -> bool:
	for tall in [1.0,1.6]:
		var hit: Dictionary = brain.game.ray(at+Vector3.UP*tall,from+Vector3.UP*1.6,brain.squad.rids+[brain.game.player.get_rid()])
		if hit.is_empty() or hit.position.distance_to(at)>4.0 or not solid(hit.collider):
			return false
	return true


func crowded(at: Vector3) -> int:
	var close := 0
	for other in brain.squad.brains:
		if other!=brain and is_instance_valid(other) and (other.actor.position.distance_to(at)<2 or other.ploy.post.distance_to(at)<2):
			close += 1
	return close


static func length(path: PackedVector3Array) -> float:
	var total := 0.0
	for i in range(1,path.size()):
		total += path[i-1].distance_to(path[i])
	return total


# A defender can temporarily block sight but cannot be reserved as cover.
func solid(body: Object) -> bool:
	if not is_instance_valid(body) or body is AnimatableBody3D or body in brain.game.allies:
		return false
	return body is StaticBody3D or body.is_class("Terrain3D")


# Peeking is a free lateral step, outside the navigation path. Check its
# footing within the same step height the actor uses to cross kerbs.
func supported(at: Vector3, spot: Vector3) -> bool:
	var checks := ceili(at.distance_to(spot)/.75)
	var lift := Vector3.UP*Legs.LIFT
	var level := at.y
	for i in range(1,checks+1):
		var foot := at.lerp(spot,float(i)/checks)
		var hit: Dictionary = brain.game.ray(foot+lift,foot-lift,[brain.actor.get_rid()])
		if hit.is_empty() or not solid(hit.collider) or hit.normal.y<.7 or absf(hit.position.y-level)>Legs.LIFT:
			return false
		level = hit.position.y
	return true


# The step out from cover that opens a line of fire.
func peek(at: Vector3, from: Vector3) -> Vector3:
	var side := at.direction_to(from).cross(Vector3.UP).normalized()
	for reach in [1.2,-1.2,2.2,-2.2,3.2,-3.2]:
		var spot: Vector3 = at+side*reach
		if crowded(spot) or not brain.game.ray(at+Vector3.UP,spot+Vector3.UP,[brain.actor.get_rid()]).is_empty():
			continue
		var hit: Dictionary = brain.game.ray(spot+Vector3.UP*brain.eyes.high,from+Vector3.UP,[brain.actor.get_rid()])
		if (hit.is_empty() or hit.collider==brain.eyes.prey) and supported(at,spot):
			return spot
	return Vector3.INF


# Larger ranged bodies cannot always step past a crowded doorway. Pick a
# short route to a free side of the last contact, off the player's feet.
func side_route(from: Vector3, spin: float, space: float) -> Vector3:
	var body: CharacterBody3D = brain.actor
	var out := (body.position-from)*Vector3(1,0,1)
	var reach := clampf(out.length(),space,12.0)
	for angle in [1.05,-1.05,1.65,-1.65,2.1,-2.1]:
		var at := from+out.normalized().rotated(Vector3.UP,spin*angle)*reach
		if crowded(at):
			continue
		var hit: Dictionary = brain.game.ray(at+Vector3.UP*brain.eyes.high,from+Vector3.UP,[body.get_rid()])
		if hit and hit.collider!=brain.eyes.prey:
			continue
		var path: PackedVector3Array = brain.squad.host.route_between(body.position,at)
		if path.size()<2 or path[-1].distance_to(at)>.9 or crowded(path[-1]) or length(path)>15:
			continue
		var away := true
		for i in range(1,path.size()):
			if Geometry3D.get_closest_point_to_segment(from,path[i-1],path[i]).distance_to(from)<2.3:
				away = false
				break
		if away:
			return path[-1]
	return Vector3.INF
