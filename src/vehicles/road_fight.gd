class_name RoadFight
extends Node3D

# A fight on the move. begin() puts enemy vehicles and beasts on the ground near `at` and they hunt the truck, or whoever is on foot.
# Rows: {"kind":"buggy"|"gunner"|"rammer"|"marauder"|"dragoon","at":Vector3}. A row's `at` is an offset from the fight's `at`; leave it out
# and the row is placed in a loose column. `after` (seconds) holds a row back so waves can roll in behind the truck.
signal cleared
signal wrecked(count_left: int)
# The truck was towed home, or a save was loaded. The fight has ended itself and nothing was won.
signal lost

const COLUMN := 9.0
var game
var cars := []
var beasts := []
var waiting := []
var charging: RoadCar
var hold := 0.0
var live := true
var clock := 0.0
var killed := 0
var query := PhysicsRayQueryParameters3D.new()
var refresh := 0


static func begin(session, rows: Array, at: Vector3) -> RoadFight:
	var fight := RoadFight.new()
	fight.game = session
	fight.name = "RoadFight"
	session.add_child(fight)
	fight.setup(rows,at)
	return fight


# Records join the session's own list, so names, health bars and experience work as for anyone else.
static func enlist(session) -> Dictionary:
	var catalog: Dictionary = session.data("vehicles/raiders").vehicles
	for id: String in catalog:
		var row: Dictionary = catalog[id]
		session.enemies["road_"+id] = {"id":"road_"+id,"name":row.name,"archetype":"car","max_hp":int(row.hp),"game_damage":int(row.bullet),
			"threat":int(row.threat),"sight":120,"range":36,"speed":float(row.top),"drop":row.drop,"mesh_path":row.mesh_path}
	return catalog


func setup(rows: Array, at: Vector3) -> void:
	query.collision_mask = 1
	game.car.towed.connect(give_up)
	game.car.restored.connect(give_up)
	var catalog := enlist(game)
	var toward: Vector3 = game.car.position-at
	var heading: float = atan2(toward.x,toward.z) if Vector2(toward.x,toward.z).length()>1 else game.car.rotation.y
	for i in rows.size():
		var row: Dictionary = rows[i]
		var off: Vector3 = row.get("at",Vector3((i%2*2-1)*3.2,0,-COLUMN*i).rotated(Vector3.UP,heading))
		var entry := {"kind":String(row.kind),"at":at+off,"heading":heading,"after":float(row.get("after",0)),"spec":catalog.get(row.kind,{})}
		if entry.spec.is_empty() and not game.enemies.has(entry.kind):
			push_warning("RoadFight: unknown kind "+entry.kind)
			continue
		waiting.append(entry)
	muster()


func left() -> int:
	return cars.size()+beasts.size()+waiting.size()


func muster() -> void:
	for row in waiting.duplicate():
		if row.after>clock:
			continue
		waiting.erase(row)
		var at: Vector3 = row.at
		if clock>0:
			at = behind(48+randf()*12)
		at.y = ground(at)+.1
		if row.spec.is_empty():
			var beast := RoadBeast.new(self,row.kind,at)
			beasts.append(beast)
			apart(beast.body)
			continue
		var car := RoadCar.make(self,row.kind,row.spec,at,row.heading if clock==0 else game.car.rotation.y)
		car.died.connect(fallen)
		add_child(car)
		apart(car)
		if clock>0 or game.car.linear_velocity.length()>8:
			# Join at the truck's own speed, or they would never arrive.
			car.vel = game.car.linear_velocity*Vector3(1,0,1)
			car.yaw = atan2(car.vel.x,car.vel.z) if car.vel.length()>4 else car.yaw
		cars.append(car)


# The pack settles its own shoves in _physics_process, so its bodies pass through each other here.
func apart(body: CharacterBody3D) -> void:
	for other in cars+beasts.map(func(beast): return beast.body):
		if other!=body and is_instance_valid(other):
			other.add_collision_exception_with(body)
			body.add_collision_exception_with(other)


# Height of the land where nothing is streamed in.
func ground(point: Vector3) -> float:
	var world = game.corridor
	var at: Vector3 = point-world.position
	return world.position.y+(world.relief.deck(at.x,at.z)+.2 if world.roads[0].nearby(at,0) else world.relief.grade(at.x,at.z))


func probe(from: Vector3, to: Vector3) -> PhysicsRayQueryParameters3D:
	query.from = from
	query.to = to
	return query


# Cars and people never count as ground or walls. They have their own rules.
func ignore() -> void:
	var out: Array[RID] = [game.car.get_rid(),game.player.get_rid()]
	for body in game.targets:
		if is_instance_valid(body):
			out.append(body.get_rid())
	query.exclude = out


func may_charge(car: RoadCar) -> bool:
	if charging==car:
		return true
	if is_instance_valid(charging) and not charging.dead or hold>0:
		return false
	charging = car
	hold = 1.6
	return true


# One on the roof at a time. The rest run alongside and wait.
func may_leap(beast: RoadBeast) -> bool:
	return not beasts.any(func(other): return other!=beast and (other.leap or other.ride>0))


# Two guns at a time, whichever are nearest.
func may_shoot(car: RoadCar) -> bool:
	var closer := 0
	for other in cars:
		if other!=car and other.spec.bullet>0 and other.position.distance_squared_to(game.car.position)<car.position.distance_squared_to(game.car.position):
			closer += 1
	return closer<2


func behind(far: float) -> Vector3:
	var truck = game.car
	var at: Vector3 = truck.position if truck.driving else game.player.position
	var way: Vector3 = truck.linear_velocity*Vector3(1,0,1)
	way = way.normalized() if way.length()>5 else truck.global_basis.z*Vector3(1,0,1)
	var world = game.corridor
	if world.roads[0].nearby(at-world.position,25):
		var north: float = world.position.z-at.z+(far if way.z>0 else -far)
		return world.position+world.roads[0].at_north(north)
	return at-way*far


func rejoin(car: RoadCar) -> bool:
	var at := behind(58+randf()*10)
	var eye := get_viewport().get_camera_3d()
	if eye and car.position.distance_to(eye.global_position)<70 and eye.is_position_in_frustum(car.position):
		return false
	for other in cars:
		if other!=car and other.position.distance_to(at)<8:
			return false
	at.y = ground(at)+.3
	car.position = at
	car.vel = game.car.linear_velocity*Vector3(1,0,1)
	var way: Vector3 = game.car.position-at
	car.yaw = atan2(way.x,way.z)
	car.spin = 0
	car.grounded = false
	return true


func fallen(car: RoadCar) -> void:
	cars.erase(car)
	if charging==car:
		charging = null
	loot(car.spec.drop,car.spec.name)
	game.car.patch(12)
	tally()


# Straight into the bag. Nobody stops a fight to pick up a bumper.
func loot(drop: Dictionary, title: String) -> void:
	var gain := {}
	for id in drop:
		gain[id] = int(drop[id])
	if gain and game.bag.exchange(gain):
		var words := []
		for id in gain:
			words.append("+%d %s" % [gain[id],String(id).replace("_"," ").capitalize()])
		game.notify.call_deferred(title+" wrecked   ·   "+"  ".join(words))


func tally() -> void:
	killed += 1
	wrecked.emit(left())
	if left()==0 and live:
		live = false
		cleared.emit()
		retire()


func _physics_process(delta: float) -> void:
	clock += delta
	hold = maxf(0,hold-delta)
	refresh -= 1
	if refresh<=0:
		refresh = 20
		ignore()
	if not live:
		return
	muster()
	for beast: RoadBeast in beasts.duplicate():
		if not beast.tick(delta):
			beasts.erase(beast)
			tally()
	# Friends shoulder each other apart.
	for i in cars.size():
		for j in range(i+1,cars.size()):
			var a: RoadCar = cars[i]
			var b: RoadCar = cars[j]
			var hit := RoadHit.meet(a.position,a.yaw,a.half,b.position,b.yaw,b.half)
			if hit.is_empty():
				continue
			var blow := RoadHit.bounce(a.vel,a.spec.mass,b.vel,b.spec.mass,hit.way,.2)
			b.vel += blow[0]
			a.vel -= blow[0]*b.spec.mass/a.spec.mass
			a.position -= hit.way*hit.depth*.5
			b.position += hit.way*hit.depth*.5


func give_up() -> void:
	if live:
		live = false
		lost.emit()
		end()


# Leave the hulks burning a while after a win.
func retire() -> void:
	create_tween().tween_callback(queue_free).set_delay(RoadWreck.BURNT+1)


# Take everything off the road at once. Emits nothing.
func end() -> void:
	live = false
	for beast: RoadBeast in beasts:
		beast.leave()
	beasts.clear()
	waiting.clear()
	for car in cars:
		game.targets.erase(car)
	cars.clear()
	queue_free()


func _exit_tree() -> void:
	for body in get_children():
		if body is RoadCar:
			game.targets.erase(body)
