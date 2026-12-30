extends RefCounted

# The cast has authored routes. Only detour where a player's building has since
# cut across a leg. Project the same oriented boxes used by the build tool.
const RADIUS := .355
const MAX_CORNERS := 48
var yard
var revision := -1
var shapes: Array[Array] = []


func _init(owner) -> void:
	yard = owner


static func flat(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)


static func world(p: Vector2) -> Vector3:
	return Vector3(p.x,0.,p.y)


# Cache by edit, including a same-count move or a door changing its state.
func refresh() -> void:
	if revision==yard.layout:
		return
	revision = yard.layout
	shapes.clear()
	for piece in yard.placed.values():
		if piece.get_meta("open",false) or piece.get_meta("opened",false):
			continue
		for box in piece.get_meta("boxes"):
			if box[0].y+box[1].y<.26 or box[0].y-box[1].y>1.76:
				continue
			var centre := flat(box[0])
			var half := flat(box[1])+Vector2.ONE*RADIUS
			var bounds := Rect2(centre,Vector2.ZERO).grow(half.length())
			shapes.append([centre,half,box[2],box[3],bounds])


func blocked(point: Vector2) -> bool:
	for shape in shapes:
		var d: Vector2 = point-shape[0]
		if absf(d.dot(shape[2]))<shape[1].x and absf(d.dot(shape[3]))<shape[1].y:
			return true
	return false


# Return the first box a swept player-width segment touches. Slab tests are
# done in each piece's local axes so a diagonal wall needn't block its whole lot.
func obstacle(a: Vector2, b: Vector2) -> int:
	var line := b-a
	var zone := Rect2(a.min(b),line.abs()).grow(.005)
	var nearest := INF
	var found := -1
	for i in shapes.size():
		var box := shapes[i]
		if not zone.intersects(box[4],true):
			continue
		var d: Vector2 = a-box[0]
		var lo := 0.
		var hi := 1.
		for j in 2:
			var start := d.dot(box[2+j])
			var change := line.dot(box[2+j])
			var r: float = box[1][j]
			if absf(change)<.00001:
				if absf(start)>r:
					hi = -1.
				continue
			var one := (-r-start)/change
			var two := (r-start)/change
			lo = maxf(lo,minf(one,two))
			hi = minf(hi,maxf(one,two))
		if lo<=hi and lo<nearest:
			found = i
			nearest = lo
	return found


func clear_ground(body: Node3D, at: Vector2) -> bool:
	var p := world(at)
	var hit: Dictionary = yard.game.ray(p+Vector3.UP*.25,p+Vector3.DOWN*.48,[body.get_rid()])
	return hit and hit.normal.y>.85 and absf(hit.position.y)<.21 and hit.collider is StaticBody3D


func vacant(body: Node3D, old: Vector2) -> Vector2:
	if not blocked(old):
		return old
	for ring in range(1,15):
		for j in 16:
			var at := old+Vector2.from_angle(j*TAU/16.)*ring*.28
			if not blocked(at) and clear_ground(body,at):
				return at
	return Vector2.INF


# People aren't saved buildings. During restore they yield once, before the
# first visible frame. In play they take the longer route on their own legs.
func resume() -> void:
	refresh()
	for body in yard.game.people.here.values():
		if not is_instance_valid(body) or not body is Person:
			continue
		var p := flat(body.global_position)
		var open := vacant(body,p)
		if open.is_finite() and open!=p:
			body.evasion = null
			body.global_position = world(open)
			body.ground()


func clear_edge(person: Node3D, a: Vector2, b: Vector2) -> bool:
	var offset := (b-a).normalized().orthogonal()*.28
	for side in [offset,-offset]:
		var lift := Vector3.UP*.83+world(side)
		var hit: Dictionary = yard.game.ray(world(a)+lift,world(b)+lift,[person.get_rid()])
		if hit and hit.collider is StaticBody3D and not hit.collider is Person:
			return false
	return true


# Expand the corners of intersecting pieces in order of shortest total walk.
# A solid enclosure stops the person on this side instead of crossing a wall.
func route(person: Node3D, destination: Vector3) -> PackedVector3Array:
	refresh()
	var start := flat(person.global_position)
	var goal := vacant(person,flat(destination))
	var way := PackedVector3Array()
	if not goal.is_finite():
		return way
	if obstacle(start,goal)<0:
		way.append(world(goal))
		return way
	var frontier := [start]
	var lengths := {start:0.}
	var parents := {}
	var done := {}
	for step in MAX_CORNERS:
		if frontier.is_empty():
			break
		var best := 0
		var cost := INF
		for i in frontier.size():
			var score: float = lengths[frontier[i]]+goal.distance_to(frontier[i])
			if score<cost:
				best = i
				cost = score
		var a: Vector2 = frontier.pop_at(best)
		done[a] = true
		var wall := obstacle(a,goal)
		if wall<0:
			if not clear_edge(person,a,goal):
				continue
			way.append(world(goal))
			while a!=start:
				way.insert(0,world(a))
				a = parents[a]
			return way
		var box := shapes[wall]
		for x in [-1,1]:
			for z in [-1,1]:
				var c: Vector2 = box[0]+box[2]*x*(box[1].x+.16)+box[3]*z*(box[1].y+.16)
				var length: float = lengths[a]+c.distance_to(a)
				if done.has(c) or lengths.get(c,INF)<=length or obstacle(a,c)>=0:
					continue
				if not clear_ground(person,c) or not clear_edge(person,a,c):
					continue
				if not lengths.has(c):
					frontier.append(c)
				lengths[c] = length
				parents[c] = a
	return way


func follow(person, delta: float) -> Vector3:
	var target: Vector3 = person.going
	if person.plan!=revision or person.plan!=yard.layout or target!=person.planned:
		person.legs = route(person,target)
		person.plan = revision
		person.planned = target
		if person.legs.is_empty():
			person.play("idle")
		elif person.clip=="idle":
			person.play("run" if person.hiding else "walk")
	if person.legs.is_empty():
		person.wait -= delta
		if person.wait<0.:
			person.wait = 2.
			person.plan = -1
		return Vector3.INF
	if person.legs.size()>1 and flat(person.global_position).distance_to(flat(person.legs[0]))<.07:
		person.legs.remove_at(0)
	return person.legs[0]
