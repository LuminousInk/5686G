extends RefCounted

# What stands on what. Piece-to-piece tests use plain boxes, so they are right even before physics catches up.
var yard
var stale := true
var standing := {}
var lifted := {}
var rids: Array[RID] = []


func _init(owner) -> void:
	yard = owner


func refresh() -> void:
	if not stale:
		return
	stale = false
	rids.clear()
	for body in yard.placed.values():
		rids.append(body.get_rid())
	standing = rooted()
	lifted = rooted(yard.hand.carry) if yard.hand.carried() else {}


func bodies() -> Array[RID]:
	refresh()
	return rids.duplicate()


# Pieces with a chain of touching structure down to the ground. Loose items need the ground or a deck under them.
func rooted(without := Vector3.INF) -> Dictionary:
	var found := {}
	var open := []
	for point in yard.placed:
		if point.y<.02 and point!=without:
			found[point] = true
			open.append(point)
	while open:
		var at: Vector3 = open.pop_back()
		var host: StaticBody3D = yard.placed[at]
		if host.get_meta("piece") not in BuildBook.FRAME:
			continue
		var grown := BuildBook.boxes(host.get_meta("piece"),at,host.get_meta("turn"),.05)
		for point in yard.placed:
			if found.has(point) or point==without or point.distance_squared_to(at)>30:
				continue
			var body: StaticBody3D = yard.placed[point]
			var id: String = body.get_meta("piece")
			if BuildBook.meet(grown,body.get_meta("boxes")) if id in BuildBook.FRAME else on_deck(point,host):
				found[point] = true
				open.append(point)
	return found


func on_deck(point: Vector3, host: StaticBody3D) -> bool:
	if host.get_meta("piece") not in BuildBook.DECKS:
		return false
	var at: Vector3 = host.get_meta("at")
	if absf(at.y+BuildBook.SIZE[host.get_meta("piece")].y-point.y)>.06:
		return false
	var local := (point-at).rotated(Vector3.UP,-deg_to_rad(host.get_meta("turn")))
	return absf(local.x)<=1.01 and absf(local.z)<=1.01


# Would a piece here rest on something that itself stands?
func held(id: String, point: Vector3, turn: float) -> bool:
	refresh()
	var roots: Dictionary = lifted if yard.hand.carried() else standing
	var frame := id in BuildBook.FRAME
	if point.y<.02 and level(id,point,turn):
		return true
	var grown := BuildBook.boxes(id,point,turn,.05) if frame else []
	for at in roots:
		if at.distance_squared_to(point)>30:
			continue
		var host: StaticBody3D = yard.placed[at]
		if BuildBook.meet(grown,host.get_meta("boxes")) and host.get_meta("piece") in BuildBook.FRAME if frame else on_deck(point,host):
			return true
	return false


func level(id: String, point: Vector3, turn: float) -> bool:
	var ways := [Vector3.ZERO]
	if id in BuildBook.FRAME:
		var half: Vector3 = BuildBook.SIZE[id]*.4
		for x in [-1,1]:
			for z in [-1,1]:
				ways.append(Vector3(half.x*x,0,half.z*z).rotated(Vector3.UP,deg_to_rad(turn)))
	var skip: Array = [yard.game.player.get_rid(),yard.game.car.get_rid()]+bodies()
	for way in ways:
		var at: Vector3 = point+way
		var below: Dictionary = yard.game.ray(at+Vector3.UP*(.5 if id=="foundation" else .3),at-Vector3.UP*.3,skip)
		if below.is_empty() or below.normal.y<.98:
			return false
		if id=="foundation":
			if below.position.y<-.1 or below.position.y>.36:
				return false
		elif below.collider.name != &"DepotYard" or absf(below.position.y)>.02:
			return false
	return true


func clash(id: String, point: Vector3, turn: float) -> StaticBody3D:
	var mine := BuildBook.boxes(id,point,turn,-.1 if id in BuildBook.FRAME or BuildKits.has(id) else -.01)
	for at in yard.placed:
		if at==yard.hand.carry:
			continue
		var body: StaticBody3D = yard.placed[at]
		if id!="boxcar_gate" and body.get_meta("piece")!="boxcar_gate" and at.distance_squared_to(point)>36:
			continue
		if at==point or (not BuildBook.passes(id,body.get_meta("piece")) and BuildBook.meet(mine,body.get_meta("boxes"))):
			return body
	return null


# How many pieces would lose their footing without this one.
func burden(point: Vector3) -> int:
	return yard.placed.size()-1-rooted(point).size()

