class_name CrewLife
extends RefCounted

# Where the crew are at this hour: at work, eating, resting or turned in. They walk between on the yard's own paths.
const FRONT := [.1,.24,-.1,-.26,.4,-.38]
# Held weakly: the crew owns this.
var link: WeakRef
var crew: PlotCrew:
	get: return link.get_ref()
# After a load everyone is already where they should be.
var snap := true


func _init(owner_crew) -> void:
	link = weakref(owner_crew)


# The act has its own clock. Outside it the yard keeps day hours.
func hour() -> float:
	var said: String = crew.game.director.hours.clock() if crew.game.director and crew.game.director.acting else ""
	if said.is_empty():
		return 12.0
	return fmod(float(said.get_slice(":",0)),12)+float(said.get_slice(":",1).left(2))/60+(12 if said.ends_with("pm") else 0)


# Turns are staggered so a building is never left empty all at once.
func shift(k: int, at: float, clock: int) -> String:
	if at>=21 or at<5.5:
		return "work" if k%3==0 else "sleep"
	var turn := (clock+k*105)%300
	if at>=19:
		return "eat" if turn<130 else "rest" if turn<180 else "work"
	return "work" if turn<210 else "eat" if turn<255 else "rest"


func direct() -> void:
	var game = crew.game
	var defense = game.yard.defense
	# Paths have to know about anything that was just built, once there is anybody to walk them.
	if defense.changed and not defense.baking and crew.working():
		defense.bake()
	var at := hour()
	var moves := 0
	var posts := {}
	for i in crew.plots.sites.size():
		if not crew.plots.sites[i].building:
			continue
		var slot := 0
		for id in crew.plots.sites[i].crew:
			# Counted by building, so one person changing jobs does not move anybody else.
			var k: int = i*2+slot
			var doing := shift(k,at,crew.clock)
			# All hands to a building that is going up or needs mending, bar whoever is asleep.
			if doing!="sleep" and crew.mending(i):
				doing = "build"
			posts[id] = [i,slot,doing,k,int(crew.plots.sites[i].tier)]
			slot += 1
	for id in game.people.here:
		var body: Person = game.people.here[id]
		var post: Array = posts.get(id,[])
		if body.post_of==post or body.busy or body.hiding or body.working or (moves>=3 and not snap):
			continue
		var spots := places(post) if post else []
		if post and spots.is_empty():
			continue
		body.post_of = post
		moves += 1
		body.employ(spots,snap and not post.is_empty())
	snap = false


func places(post: Array) -> Array:
	var plots = crew.plots
	var i: int = post[0]
	var k: int = post[3]
	match post[2]:
		"work": return bench(i,post[1])
		"build": return bench(i,post[1],"hammer")
		"sleep":
			var home := i
			for n in plots.sites.size():
				if plots.sites[n].building=="bunkhouse":
					home = n
			var door := bench(home,0)
			return [{"at":door[0].at,"face":door[0].face,"clip":"inside"}] if door else []
		"eat":
			var table := Vector3(crew.book.supper[0],0,crew.book.supper[1])
			for n in plots.sites.size():
				if plots.sites[n].building=="mess_hall":
					var front := bench(n,2)
					table = Vector3(front[0].at[0],0,front[0].at[1]) if front else table
			return around(table,k,"sit" if k%2 else "talk")
	var spot: Array = crew.book.rest[k%crew.book.rest.size()]
	return around(Vector3(spot[0],0,spot[1]),k,["look","lean","sit"][k%3])


# Two marks along the front of a building, turned to the work, clear of whatever stands there.
func bench(i: int, slot: int, tool := "") -> Array:
	var plots = crew.plots
	var frame: Transform3D = plots.place(i)
	var size: Vector3 = PlotBuild.size_of(plots.plan.plots[i])
	var job: Dictionary = crew.book.jobs[plots.sites[i].building]
	var found := []
	for n in FRONT.size()*2:
		var x: float = FRONT[(n+slot*2)%FRONT.size()]*size.x
		for z in [size.z*.5-.9,size.z*.5+.7,size.z*.5+1.6]:
			var at: Vector3 = frame*Vector3(x,0,z)
			if not clear(at) or found.any(func(row): return Vector2(row.at[0]-at.x,row.at[1]-at.z).length()<1):
				continue
			var clip: String = tool if tool else job.clips[(found.size()+slot)%job.clips.size()]
			# Folk who talk or watch face out; everyone else faces the building.
			var turn: float = plots.plan.plots[i].yaw+(0.0 if clip.begins_with("talk") or clip in ["look","idle"] else 180.0)
			found.append({"at":[at.x,at.z],"face":turn,"clip":clip})
			break
		if found.size()==2:
			break
	return found


func around(middle: Vector3, k: int, clip: String) -> Array:
	for n in 24:
		var way := Vector3(1.3+.5*(n/8),0,0).rotated(Vector3.UP,(k*3+n)*TAU/8)
		if clear(middle+way):
			return [{"at":[middle.x+way.x,middle.z+way.z],"face":rad_to_deg(atan2(-way.x,-way.z)),"clip":clip}]
	return []


# Room to stand on open ground at walking height.
func clear(at: Vector3) -> bool:
	var game = crew.game
	var floor_hit: Dictionary = game.ray(at+Vector3.UP*2.4,at+Vector3.DOWN,[game.player.get_rid()])
	if not floor_hit or floor_hit.position.y>.45 or floor_hit.position.y<-.4:
		return false
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = CapsuleShape3D.new()
	probe.shape.radius = .3
	probe.shape.height = 1.4
	probe.collision_mask = 1
	probe.transform = Transform3D(Basis.IDENTITY,floor_hit.position+Vector3.UP*1.0)
	return game.get_world_3d().direct_space_state.intersect_shape(probe,4).all(func(hit): return hit.collider is Person or hit.collider==game.player)


# Corners to walk through, or nothing when the straight line has to do.
func route(from: Vector3, to: Vector3) -> Array:
	var path: PackedVector3Array = crew.game.yard.defense.route_between(Vector3(from.x,0,from.z),Vector3(to.x,0,to.z))
	if path.size()<3 or Vector2(path[-1].x-to.x,path[-1].z-to.z).length()>1.6:
		return []
	return Array(path.slice(1,-1)).map(func(p): return [p.x,p.z])
