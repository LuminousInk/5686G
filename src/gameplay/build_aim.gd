extends RefCounted

# Finds the spot in view for the piece in hand and holds on to a snap.
const NEAR := 1.4
const KEEP := 1.95
const GRIP := .4
const REACH := 8.0
var yard
var game
var free := false
var hold := 6.5
var turn := 0.0
var carry := Vector3.INF
var at := Vector3.INF
var flow := Vector3.INF
var angle := 0.0
var snapped := false
var stuck := Vector3.INF
var problem := ""
var beat := 0
# Place is still held down, so a row keeps going as the eye moves along it.
var pull := false


func _init(owner) -> void:
	yard = owner
	game = owner.game


func carried() -> bool:
	return carry!=Vector3.INF


func current() -> String:
	return yard.placed[carry].get_meta("piece") if carried() else yard.IDS[yard.selected]


func solve() -> void:
	var id := current()
	var eye: Camera3D = game.player.camera
	var from := eye.global_position
	var way := -eye.global_basis.z
	var hit: Dictionary = game.ray(from,from+way*REACH,[game.player.get_rid()])
	var far := minf(from.distance_to(hit.position) if hit else REACH,hold)
	var was := snapped
	snapped = false
	if not free and socket(id,from,way,far):
		snapped = true
		if not was or at!=stuck:
			yard.feel.tick()
		stuck = at
		problem = yard.site(id,at,false,angle)
		return
	stuck = Vector3.INF
	angle = BuildBook.angle(turn)
	flow = surface(id,from+way*far,hit if hit and from.distance_to(hit.position)<=hold+.01 else {})
	at = BuildBook.tidy(Vector3(snappedf(flow.x,.02),flow.y,snappedf(flow.z,.02))) if flow!=Vector3.INF else Vector3.INF
	problem = yard.site(id,at,false,angle) if at!=Vector3.INF else ""


# Between full searches a loose piece still follows the eye every tick. Rays only, no fitting.
func follow() -> void:
	var eye: Camera3D = game.player.camera
	var from := eye.global_position
	var way := -eye.global_basis.z
	var hit: Dictionary = game.ray(from,from+way*REACH,[game.player.get_rid()])
	var far := minf(from.distance_to(hit.position) if hit else REACH,hold)
	var next := surface(current(),from+way*far,hit if hit and from.distance_to(hit.position)<=hold+.01 else {})
	if next!=Vector3.INF:
		flow = next


# The nearest open socket along the line of sight. The one already held wins ties, so small movements never flicker.
func socket(id: String, from: Vector3, way: Vector3, far: float) -> bool:
	var ref := from+way*far
	var found := {}
	var lift: float = BuildBook.SIZE[id].y*.5
	for point in yard.placed:
		if point==carry or point.distance_squared_to(ref)>42:
			continue
		var host: StaticBody3D = yard.placed[point]
		var basis := Basis(Vector3.UP,deg_to_rad(host.get_meta("turn")))
		for offer in BuildBook.offers(host.get_meta("piece"),id):
			var spot: Vector3 = BuildBook.tidy(point+basis*offer[0])
			var gap := spot+Vector3.UP*lift-from
			var along := gap.dot(way)
			var off := (gap-way*along).length()
			var held := spot.distance_squared_to(stuck)<.01
			if along<.5 or along>REACH+1 or off>(KEEP if held else NEAR):
				continue
			var yaw: float = host.get_meta("turn")+rad_to_deg(offer[1])
			if offer[2]>0:
				var step := rad_to_deg(offer[2])
				yaw += roundf(wrapf(turn-yaw,-180,180)/step)*step
			# A row being pulled out stays straight.
			if pull and BuildBook.RUNS.has(id) and absf(wrapf(turn-yaw,-180,180))>1:
				continue
			var score := off+along*.08+maxf(0,along-far-1.2)*.5+absf(wrapf(turn-yaw,-180,180))/180*.6-(GRIP if held else 0.0)
			var key := spot.snapped(Vector3(.05,.05,.05))
			if not found.has(key) or score<found[key][0]:
				found[key] = [score,spot,BuildBook.angle(yaw)]
	var list := found.values()
	list.sort_custom(func(a,b): return a[0]<b[0])
	var full := []
	for row in list.slice(0,8):
		if row[1].y>-.02 and not yard.support.clash(id,row[1],row[2]) and (BuildKits.has(id) or yard.support.held(id,row[1],row[2])):
			# A plan needs a lot of room, so look past spots that cannot take it.
			if BuildKits.has(id) and yard.site(id,row[1],false,row[2]):
				full = row if full.is_empty() else full
				continue
			at = row[1]
			angle = row[2]
			return true
	if full:
		at = full[1]
		angle = full[2]
	return not full.is_empty()


# Straight down from the aimed point to the ground or a deck.
func surface(id: String, point: Vector3, hit: Dictionary) -> Vector3:
	if hit and hit.normal.y<.7:
		point = hit.position+hit.normal*(minf(BuildBook.SIZE[id].z,BuildBook.SIZE[id].x)*.5+.04)
	var below: Dictionary = game.ray(point+Vector3.UP*.1,point+Vector3.DOWN*7,[game.player.get_rid()])
	if below.is_empty():
		return Vector3.INF
	var y: float = below.position.y
	if below.collider.has_meta("piece") and below.collider.get_meta("piece") in BuildBook.DECKS:
		y = below.collider.get_meta("at").y+BuildBook.SIZE[below.collider.get_meta("piece")].y
	return Vector3(point.x,y,point.z)
