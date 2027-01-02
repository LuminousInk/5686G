extends Node3D

# The authored yard and the opening share a world and a metric origin.
# This layer owns only the convoy and its belongings.
const Actor = preload("res://first_watch/actors/actor.gd")
const Cast = preload("res://first_watch/story/roster.gd")
const Prefs = preload("res://first_watch/ui/preferences.gd")
const ANGLE := .8
var k := preload("res://first_watch/stage/hardware.gd").new()
var ward := preload("res://first_watch/stage/ward.gd").new()
var fire := preload("res://first_watch/stage/hearth.gd").new()
var flag := preload("res://first_watch/stage/banner.gd").new()
var pool := preload("res://first_watch/stage/motor_pool.gd").new()
var shop := preload("res://first_watch/stage/workshop.gd").new()
var furnishings := preload("res://first_watch/stage/outfit.gd").new()
var people := {}
var actors := {}
var posts := {}
var game
var attending := ""
var treating := true
var bases := {}
var stations := {}
var packed_posts := {}
var packed := false
var industrial := -1
var record: ConvoyState
var intro := true
var pantry_amount_labels: Array[Label3D] = []
var pantry_day_labels: Array[Label3D] = []
var pantry_readout_key := Vector3i(-1,-1,-1)
var pantry_readout_wait := 0.0


func pitch(session, layout: Dictionary, data: ConvoyState) -> void:
	name = "Encampment"
	game = session
	bases = layout.posts
	posts = bases.duplicate(true)
	packed_posts = layout.packed
	record = data
	place(ward,"tent")
	ward.pitch(k)
	place(fire,"fire")
	fire.build(k)
	place(flag,"colors")
	flag.build(k)
	add_child(pool)
	pool.build(k,self)
	add_child(shop)
	shop.build(k,self)
	bind_pantry_readout()
	for id in ConvoyState.CREW:
		_member(id)
	furnishings.lay_out(k,self)
	if game:
		# Empty shed plots keep their signs and prices. Their loose debris
		# is replaced by the crew's own salvage and the camp they set up.
		for i in game.plots.sites.size():
			var plot: Dictionary = game.plots.plan.plots[i]
			if plot.size=="major":
				if plot.position[0]<0:
					industrial = i
				game.plots.show_site(i)
		var old = game.get_parent().get_node("Ticket")
		old.hide()
		old.collision_layer = 0
		game.people.refresh()
		game.people.pause = 5.
	sync(data)


# Existing pantry shelf rails already frame the water can, grits and jerky.
# Attach text only to that actual housing, never create another board,
# geometry, collider or an available ration item.
func bind_pantry_readout() -> void:
	if not is_instance_valid(game):
		return
	var chest: Node3D = game.get_parent().get_node_or_null("SupplyLocker/RationChest") as Node3D
	if not chest:
		return
	for side: float in [-1.0,1.0]:
		var face_yaw := PI if side<0.0 else 0.0
		var amounts := k.words(chest,Vector3(0,.84,side*.289),"",.045,"e1dbc0",face_yaw)
		var days := k.words(chest,Vector3(0,-.405,side*.289),"",.045,"e1dbc0",face_yaw)
		amounts.name = "CrewStockRear" if side<0.0 else "CrewStockFront"
		days.name = "CrewDawnsRear" if side<0.0 else "CrewDawnsFront"
		for label: Label3D in [amounts,days]:
			label.double_sided = false
			label.visibility_range_end = 9.0
			label.hide()
		pantry_amount_labels.append(amounts)
		pantry_day_labels.append(days)


func refresh_pantry_readout() -> void:
	if pantry_amount_labels.is_empty() or not is_instance_valid(game) or not is_instance_valid(game.bag):
		return
	var active: bool = record!=null and record.active()
	var water: int = game.bag.count("water") if active else 0
	var food: int = game.bag.count("food") if active else 0
	# Full seven-person dawn meals from current stock only, not a promise
	# about future harvests, raids or deliveries.
	var full_dawns := floori(float(mini(water,food))/float(ConvoyState.SIZE))
	var key := Vector3i(water,food,full_dawns) if active else Vector3i(-1,-1,-1)
	if key==pantry_readout_key:
		return
	pantry_readout_key = key
	for label: Label3D in pantry_amount_labels:
		if not is_instance_valid(label):
			continue
		label.visible = active
		label.text = "WATER %d   FOOD %d"%[water,food]
	for label: Label3D in pantry_day_labels:
		if not is_instance_valid(label):
			continue
		label.visible = active
		label.text = "%d CREW   %d FULL DAWNS"%[ConvoyState.SIZE,full_dawns]
		label.modulate = Color("df9171") if full_dawns==0 else Color("e1dbc0")


func _exit_tree() -> void:
	# The original locker belongs to the host, not this camp node.
	# Leave its existing geometry and other labels untouched.
	for label: Label3D in pantry_amount_labels+pantry_day_labels:
		if is_instance_valid(label):
			label.queue_free()
	pantry_amount_labels.clear()
	pantry_day_labels.clear()


func xy(id: String) -> Vector3:
	return Vector3(posts[id][0],0,posts[id][1])


func heading(id: String) -> float:
	return deg_to_rad(posts[id][2])


func station(parent: Node, id: String) -> Node3D:
	var root: Node3D = k.pivot(parent,id.to_pascal_case(),xy(id),heading(id))
	stations[id] = root
	return root


func place(root: Node3D, id: String) -> void:
	root.position = xy(id)
	root.rotation.y = heading(id)
	root.name = id.to_pascal_case()
	stations[id] = root
	add_child(root)


func _member(id: String) -> void:
	var who := StaticBody3D.new()
	place(who,id)
	who.set_meta("camp",id)
	who.set_meta("person",id)
	who.set_meta("eyes",1.24 if id=="nettie" else 1.627)
	var form := CapsuleShape3D.new()
	form.height = 1.302 if id=="nettie" else 1.748
	form.radius = .295
	var collider := CollisionShape3D.new()
	collider.shape = form
	collider.position.y = form.height*.5
	who.add_child(collider)
	var actor := Actor.new()
	actor.name = "Survivor"
	who.add_child(actor)
	actor.dress(Cast.LOOKS[id])
	actor.pose("sit" if id=="nettie" else "low" if id=="pilar" else "rest",0.,.18+float(actors.size())*.217)
	actor.anim.speed_scale = .9-.042*actors.size()
	k.shadow(who,Vector3.ZERO,1.14,1.21)
	people[id] = who
	actors[id] = actor


func aim_at(id: String) -> Vector3:
	if id in people:
		var a: Node3D = people[id]
		return a.global_position+Vector3.UP*(.81 if id in ["nettie","pilar"] else 1.234)
	if id=="truck" and id in record.fixed and game:
		return game.car.global_position+Vector3.UP
	var h := .69 if id in ConvoyState.FINDS or id in ["fire","chair"] else 1.149
	return global_position+xy(id)+Vector3.UP*h


# A completed work order no longer has a camp interaction, but the actual
# repaired physics truck can still be explicitly located in the world.
func truck_locatable() -> bool:
	return "truck" in record.fixed and is_instance_valid(game) and is_instance_valid(game.car) and game.car.is_inside_tree() and game.car.is_visible_in_tree() and game.car.collision_layer!=0 and game.car.global_position.is_finite()


func usable(id: String) -> bool:
	if id in people:
		return people[id].visible
	if id in ConvoyState.FINDS:
		return id not in record.found
	if id in ConvoyState.COSTS:
		return id not in record.fixed
	return id=="fire" or id=="chair"


func target(eye: Vector3, forward: Vector3, only_mara := false) -> String:
	if eye.distance_squared_to(global_position+xy("fire"))>30.*30.:
		return ""
	var best := -.1
	var focus := ""
	var struck = game.aim(3.28)
	if is_instance_valid(struck) and struck.has_meta("camp"):
		var id: String = struck.get_meta("camp")
		if usable(id) and (not only_mara or id=="ticket"):
			return id
	for id in posts:
		if not usable(id) or (only_mara and id!="ticket"):
			continue
		var way := aim_at(id)-eye
		var reach := 3.48 if id in people or id=="fire" else 2.83
		var range_sq := way.length_squared()
		if range_sq>reach*reach:
			continue
		var flat := way.slide(Vector3.UP)
		var dot := forward.dot(way.normalized())
		if flat.length_squared()<2.25 and forward.y<.28 and forward.y>-.42:
			dot = maxf(dot,forward.slide(Vector3.UP).normalized().dot(flat.normalized())-.065)
		if dot<(.67 if only_mara else ANGLE):
			continue
		var score := dot-.012*range_sq+(.036 if id in people else .0)
		if score<=best:
			continue
		var hit: Dictionary = game.ray(eye,eye+way,[game.player.get_rid()])
		if hit and hit.collider.get_meta("camp","")!=id and hit.position.distance_squared_to(eye+way)>.10:
			continue
		best = score
		focus = id
	return focus


func sync(data: ConvoyState, signed_now := false) -> void:
	record = data
	footprint()
	intro = not data.active()
	shop.sync(data)
	pool.sync(data.fixed)
	if flag.profile!=data.profile:
		flag.lift(data.profile,signed_now)
	if data.active():
		treating = false
	for id in people:
		var here: bool = data.day==1 or id=="ticket"
		people[id].visible = here
		people[id].collision_layer = 1 if here else 0
		actors[id].anim.active = here
	if game:
		game.plots.power.settle()
		game.plots.apply()
		game.people.refresh()
	fire.brightness = 1. if data.day==1 else .52
	refresh_pantry_readout()


func tend(id: String, speaking: bool) -> void:
	attending = id
	for person in actors:
		if person=="vance" and treating:
			continue
		var sitting: bool = person=="nettie"
		var next := "sit" if sitting else "low" if person=="pilar" and id!=person else "rest"
		if id==person and speaking:
			next = "seated_talk" if sitting else "talk"
		actors[person].pose(next,.23)


func footprint() -> void:
	# The late industrial deck takes the place of the temporary aid tent.
	# The same clock, repairs, rations and survivor move to its apron.
	if industrial<0:
		return
	var occupy: bool = game.plots.sites[industrial].clear
	if packed==occupy:
		return
	packed = occupy
	ward.visible = not packed
	for part in ward.find_children("*","StaticBody3D",true,false):
		part.collision_layer = 0 if packed else 1
	for id in packed_posts:
		posts[id] = packed_posts[id] if packed else bases[id]
		stations[id].position = xy(id)
		stations[id].rotation.y = heading(id)
	furnishings.pack(self,packed)


func _process(delta: float) -> void:
	if not game or not is_instance_valid(game.player):
		return
	footprint()
	var at: Vector3 = game.player.global_position
	pantry_readout_wait -= delta
	if pantry_readout_wait<=0.0:
		pantry_readout_wait = .5
		if not pantry_amount_labels.is_empty() and is_instance_valid(pantry_amount_labels[0]) and pantry_amount_labels[0].global_position.distance_squared_to(at)<144.0:
			refresh_pantry_readout()
	for id in actors:
		var actor: Node3D = actors[id]
		if not actor.visible or (id=="vance" and treating):
			continue
		var who: Node3D = people[id]
		var d := (at-who.global_position).slide(Vector3.UP)
		var focus: bool = id==attending or (attending.is_empty() and d.length_squared()<6.25)
		var turn := wrapf(atan2(d.x,d.z)-who.global_rotation.y,-PI,PI)
		var limit := .46 if id=="nettie" else .18 if id=="pilar" and id!=attending else PI
		actor.rotation.y = lerp_angle(actor.rotation.y,clampf(turn,-limit,limit) if focus else .0,1.-exp(-delta*6.25))
