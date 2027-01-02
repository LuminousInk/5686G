extends Node3D

const Gate = preload("res://gameplay/boxcar_gate.gd")
const WatchPrefs = preload("res://first_watch/ui/preferences.gd")

# Placed pieces and the rules for putting them down. BuildHand holds the current tool, BuildEdit changes what stands.
const IDS := ["barricade","corrugated_wall","auto_turret","generator","light","foundation","floor","wall","wall_window","doorway",
	"gate_door","half_wall","roof","stairs","fence","post","pylon","water_pump","bed","campfire","crate_box",
	"kit_shack","kit_tower","kit_nest","kit_wall","kit_water","boxcar_gate"]
var game
var rules = preload("res://gameplay/settlement_rules.gd").new(self)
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


func grid_offset(id: String) -> Vector3:
	return rules.grid_offset(id)

func overlaps(a: Vector3, id: String, b: Vector3, other: String) -> bool:
	return rules.overlaps(a,id,b,other)

func size_of(id: String) -> Vector3:
	return BuildBook.SIZE[id]

func site(id: String, point: Vector3, restoring := false, turn := 0.0) -> String:
	return rules.site(id,point,restoring,turn)

func gate_site(point: Vector3, restoring := false, turn := 0.0) -> String:
	return rules.gate_site(point,restoring,turn)

func obstruction(id: String, point: Vector3, turn: float, restoring := false) -> String:
	return rules.obstruction(id,point,turn,restoring)

func saved_car_clear(vehicle, rows: Array, atlas_pose := false) -> bool:
	return rules.saved_car_clear(vehicle,rows,atlas_pose)

static func boxes_overlap(chassis: Transform3D, half: Vector3, center: Vector3, other: Vector3) -> bool:
	return preload("res://gameplay/settlement_rules.gd").boxes_overlap(chassis,half,center,other)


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


func construct(id: String, point: Vector3, health: int, turn := 0.0, opened := false) -> void:
	var body:StaticBody3D = Gate.new() if id=="boxcar_gate" else StaticBody3D.new()
	body.position = point
	body.rotation.y = deg_to_rad(turn)
	body.set_meta("piece",id)
	body.set_meta("hp",health)
	body.set_meta("cooldown",0)
	if id=="boxcar_gate":
		body.rotation.y=0.0
		body.setup(game.corridor.resolver,specs[id],opened)
		add_child(body)
		placed[point]=body
		settle_meta(body,point,0.)
		grid.attach(body,id)
		return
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


func toggle_gate(body) -> bool:
	if not body is Gate or not placed.has(body.position) or placed[body.position]!=body:
		return false
	if not body.toggle():
		game.notify("Gate moving or passage obstructed")
		return false
	defense.changed = true
	# Opening disables the actual collision only after the leaves finish moving.
	body.motion.finished.connect(func():
		defense.changed = true
		gate_contact(body),CONNECT_ONE_SHOT)
	return true


# The real leaves have reached their commanded end. Play one licensed
# metal contact at the actual barrier, not a looping door sound or a
# synthetic success cue. Refused moves and restored pieces never enter here.
func gate_contact(body: Node3D) -> void:
	if not is_instance_valid(body) or body.is_queued_for_deletion() or not body.is_inside_tree() or placed.get(body.position)!=body:
		return
	if not is_instance_valid(game.score) or not game.score.able("impact.metal"):
		return
	var watch_active: bool = is_instance_valid(game.watch) and game.convoy.active()
	if watch_active and not WatchPrefs.options.cues:
		return
	var barrier: CollisionShape3D = body.get("barrier")
	if not is_instance_valid(barrier) or not barrier.is_inside_tree():
		return
	var gain: float = -8.0 if watch_active and WatchPrefs.options.cues==1 else -2.0
	game.score.bank.at("impact.metal",barrier.global_position,gain,.90)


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
		"boxcar_gate": return "Close boxcar gate" if body.get_meta("opened") else "Open boxcar gate"
		"gate_door": return "Close door" if body.get_meta("open",false) else "Open door"
		"bed": return "Rest" if uses.can_rest() else ""
	return ""


func use() -> bool:
	match focus():
		"Open boxcar gate","Close boxcar gate": return toggle_gate(game.aim(3))
		"Open door","Close door": return uses.swing(game.aim(3))
		"Rest": return uses.rest()
	return false


func _physics_process(_delta: float) -> void:
	wire.trace()
	if selected >= 0:
		preview()
	elif hint:
		hint = ""


