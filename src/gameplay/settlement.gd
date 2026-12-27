extends Node3D

# Placed pieces and the rules for putting them down. BuildHand holds the current tool, BuildEdit changes what stands.
const IDS := ["barricade","corrugated_wall","auto_turret","generator","light","foundation","floor","wall","wall_window","doorway",
	"gate_door","half_wall","roof","stairs","fence","post","pylon","water_pump","bed","campfire","crate_box",
	"kit_shack","kit_tower","kit_nest","kit_wall","kit_water"]
var game
var specs := {}
var placed := {}
var selected := -1
var last := IDS.find("foundation")
var ghost := BuildGhost.new()
var hint := ""
var defense
var grid
var hand
var edit
var support
var uses
var wire
var feel
var bar
var skin


func _ready() -> void:
	game = get_parent()
	grid = preload("res://gameplay/power_grid.gd").new(self)
	wire = preload("res://gameplay/build_wire.gd").new(self)
	hand = preload("res://gameplay/build_hand.gd").new(self)
	support = preload("res://gameplay/build_support.gd").new(self)
	uses = preload("res://gameplay/build_use.gd").new(self)
	edit = preload("res://gameplay/build_edit.gd").new(self)
	feel = preload("res://gameplay/build_feel.gd").new(self)
	skin = preload("res://gameplay/build_skin.gd").new(self)
	for spec in game.data("buildings/settlement_pieces").buildings:
		if spec.id in IDS:
			specs[spec.id] = spec
	for id in BuildKits.PLANS:
		specs[id] = BuildKits.spec(id,specs)
	ghost.yard = self
	add_child(ghost)
	defense = preload("res://gameplay/build_defense.gd").new()
	add_child(defense)
	bar = preload("res://gameplay/build_bar.gd").new()
	bar.setup(self)
	game.hud.add_child(bar)


# Any selection means build mode is on; -1 leaves it.
func select(index: int) -> void:
	var fresh := selected<0
	hand.drop()
	selected = index if index >= 0 and index < IDS.size() else -1
	hint = ""
	if selected>=0:
		last = selected
		hand.pick(IDS[selected],fresh)
	else:
		hand.leave()


func cost(id: String) -> Dictionary:
	var price: Dictionary = specs[id].cost
	return InventoryState.payment(price)


func size_of(id: String) -> Vector3:
	return BuildBook.SIZE[id]


# Why a piece cannot stand here, or an empty string.
func site(id: String, point: Vector3, restoring := false, turn := 0.0) -> String:
	if id not in IDS or not point.is_finite():
		return "Outside build area"
	var flat := Vector2(point.x,point.z).length()
	if flat>31 or flat<8.6 or point.y<-.02 or point.y>14:
		return "Outside build area"
	if placed.size()>=BuildBook.LIMIT and not restoring and not hand.carried():
		return "Settlement is full"
	if not restoring and game.player.position.distance_to(point)>9.2:
		return "Out of reach"
	if point.distance_to(Vector3(26,0,0)) < 2:
		return "Breach reserved"
	var other = support.clash(id,point,turn)
	if other:
		return "Blocked by "+str(specs[other.get_meta("piece")].name).to_lower()
	if BuildKits.has(id):
		var fault := BuildKits.ground(self,id,point,turn)
		if fault:
			return fault
	elif not support.held(id,point,turn):
		return "Requires level ground" if point.y<.02 else "Nothing holds it up"
	var world := obstruction(id,point,turn,restoring)
	if world:
		return world
	if not restoring and not hand.carried() and not edit.stock.has(id) and not game.bag.accepts(cost(id)):
		return "Insufficient materials"
	return ""


# The world itself, people and vehicles. Other pieces are compared by their own boxes.
func obstruction(id: String, point: Vector3, turn: float, restoring := false) -> String:
	var frame := id in BuildBook.FRAME or BuildKits.has(id)
	var excluded: Array[RID] = support.bodies()
	if restoring:
		excluded.append(game.player.get_rid())
		excluded.append(game.car.get_rid())
		for enemy in game.targets:
			excluded.append(enemy.get_rid())
	var query := PhysicsShapeQueryParameters3D.new()
	query.exclude = excluded
	query.collision_mask = 1
	var basis := Basis(Vector3.UP,deg_to_rad(turn))
	for part in BuildBook.parts(id):
		var size: Vector3 = part[1]
		var low: float = .36 if id=="foundation" and point.y<.1 else .025
		var box := BoxShape3D.new()
		box.size = Vector3(maxf(.04,size.x-(.2 if frame else 0.0)),size.y-(low if id=="foundation" else 0.0),maxf(.04,size.z-(.2 if frame else 0.0)))
		query.shape = box
		query.transform = Transform3D(basis,point+basis*part[0]+Vector3.UP*(low*.5 if id=="foundation" else low))
		for hit in get_world_3d().direct_space_state.intersect_shape(query,4):
			if hit.collider!=game.player:
				return "Truck in the way" if hit.collider==game.car else "Someone is in the way" if hit.collider in game.targets else "No room here"
			if id not in BuildBook.DECKS or step_up(id,point)<0:
				return "You are in the way"
	return ""


# How far a deck lifts the player standing on its site; negative when there is no room.
func step_up(id: String, point: Vector3) -> float:
	var p: FPSController = game.player
	var rise: float = point.y+BuildBook.SIZE[id].y+.003-p.position.y
	return rise if rise>=0 and rise<=.63 and not p.test_move(p.global_transform,Vector3.UP*rise) else -1.0


func place(id: String, point: Vector3, turn := 0.0) -> bool:
	var at := BuildBook.tidy(point)
	if game.hp<=0 or site(id,at,false,turn) != "":
		return false
	return edit.put(id,at,BuildBook.angle(turn))


func construct(id: String, point: Vector3, health: int, turn := 0.0) -> void:
	var body := StaticBody3D.new()
	body.position = point
	body.rotation.y = deg_to_rad(turn)
	body.set_meta("piece",id)
	body.set_meta("hp",health)
	body.set_meta("cooldown",0)
	for part in BuildBook.parts(id) if id!="stairs" else []:
		var collision := CollisionShape3D.new()
		collision.shape = BoxShape3D.new()
		collision.shape.size = part[1]
		collision.position = part[0]
		body.add_child(collision)
	if id=="stairs":
		# One smooth ramp underfoot, however the steps look.
		var ramp := CollisionShape3D.new()
		ramp.shape = ConvexPolygonShape3D.new()
		ramp.shape.points = PackedVector3Array([Vector3(-1,0,2),Vector3(1,0,2),Vector3(-1,0,-2),Vector3(1,0,-2),Vector3(-1,2.6,-2),Vector3(1,2.6,-2)])
		body.add_child(ramp)
	var visual := Visuals.pivot(body,"VisualRoot")
	skin.dress(visual,id,point)
	if id=="auto_turret":
		body.set_meta("yaw",visual.find_child("YawPivot",true,false))
		body.set_meta("pitch",visual.find_child("PitchPivot",true,false))
	if id=="campfire":
		var glow := OmniLight3D.new()
		glow.position.y = .6
		glow.light_color = Color("ff9445")
		glow.light_energy = 2.2
		glow.omni_range = 6
		body.add_child(glow)
	add_child(body)
	placed[point] = body
	settle_meta(body,point,turn)
	grid.attach(body,id)


func settle_meta(body: StaticBody3D, point: Vector3, turn: float) -> void:
	body.set_meta("at",point)
	body.set_meta("turn",turn)
	body.set_meta("boxes",BuildBook.boxes(body.get_meta("piece"),point,turn))
	support.stale = true
	defense.changed = true


func block(parent: Node3D, size: Vector3, offset: Vector3, color: Color) -> void:
	skin.block(parent,size,offset,color)


# Take a piece away. Whatever loses its footing goes into the workshop stock.
func remove_piece(point: Vector3) -> void:
	erase(point)
	edit.settle()


func erase(point: Vector3) -> void:
	var body: StaticBody3D = placed[point]
	hand.forget(point)
	grid.remove(point)
	placed.erase(point)
	support.stale = true
	defense.changed = true
	body.collision_layer = 0
	body.queue_free()


# An attack on a piece. It falls when nothing is left of it.
func damage(point: Vector3, amount: int) -> void:
	# Undo never takes back what an attacker did.
	edit.history.clear()
	var body: StaticBody3D = placed[point]
	var left := int(body.get_meta("hp"))-amount
	body.set_meta("hp",left)
	if left<=0:
		feel.puff(self,point,BuildBook.SIZE[body.get_meta("piece")])
		remove_piece(point)


func clear() -> void:
	hand.drop()
	for point in placed.keys():
		erase(point)
	edit.history.clear()


func preview(commit := false) -> bool:
	return selected>=0 and hand.update(commit)


func piece() -> StaticBody3D:
	var body = game.aim(8)
	return body if body is StaticBody3D and body.has_meta("piece") else framed()


# Looking through a window or an empty doorway still means that piece when nothing else of ours is behind it.
func framed() -> StaticBody3D:
	var eye: Camera3D = game.player.camera
	var best := 8.0
	var found: StaticBody3D
	for body: StaticBody3D in placed.values():
		if body.get_meta("piece") not in ["doorway","wall_window"] or not body.visible:
			continue
		var size: Vector3 = BuildBook.SIZE[body.get_meta("piece")]
		var into := body.global_transform.affine_inverse()
		var from := into*eye.global_position
		var hit = AABB(Vector3(-size.x*.5,0,-size.z*.5),size).intersects_segment(from,into*(eye.global_position-eye.global_basis.z*best))
		if hit!=null:
			best = from.distance_to(hit)
			found = body
	return found


# What E does to the piece in view, or an empty string.
func focus() -> String:
	if selected>=0 or placed.is_empty() or game.car.driving:
		return ""
	var body = game.aim(3)
	if not body or not body.has_meta("piece"):
		return ""
	match body.get_meta("piece"):
		"gate_door": return "Close door" if body.get_meta("open",false) else "Open door"
		"bed": return "Rest" if uses.can_rest() else ""
	return ""


func use() -> bool:
	match focus():
		"Open door","Close door": return uses.swing(game.aim(3))
		"Rest": return uses.rest()
	return false


func _physics_process(_delta: float) -> void:
	wire.trace()
	if selected >= 0:
		preview()
	elif hint:
		hint = ""
