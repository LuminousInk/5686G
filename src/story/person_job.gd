extends RefCounted
# Work that follows a raid. It comes before the usual round, and people go to it at a run, round things and not through them.

static func due(person) -> bool:
	var job: Dictionary = person.spec.get("after",{})
	return not job.is_empty() and job.get("if",[]).all(person.game.story.has) and not job.get("unless",[]).any(person.game.story.has)


# The mark somebody keeps now.
static func home(person) -> Dictionary:
	return person.spec.after if due(person) else person.spec.spots[person.spot]


# Something has happened: go and see to it, or go back to the round.
static func review(person) -> void:
	if person.spec.has("after") and not person.hiding and not person.busy and due(person)!=person.working:
		person.working = not person.working
		person.hurry = person.working
		var to: Vector3 = person.mark(home(person))
		person.go(to,way(person,to))


static func way(person, to: Vector3) -> Array:
	var map: RID = person.game.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map)==0:
		return []
	return Array(NavigationServer3D.map_get_path(map,person.global_position,to,true,2)).slice(1,-1).map(func(p): return [p.x,p.z])
