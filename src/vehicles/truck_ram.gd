class_name TruckRam
extends RefCounted

# People are solid but not walls. The truck shoulders them aside and hurts them by speed instead of stopping dead.
const HALF := Vector2(1.08,2.86)
# A boosted ram is the hardest thing the truck can do.
const BOOSTED := 2.6
var car
var game
var thrown := {}
var struck := {}
var ignored := []


func _init(vehicle) -> void:
	car = vehicle
	game = car.game


func tick(delta: float) -> void:
	for body in thrown.keys():
		if not is_instance_valid(body) or thrown[body].length()<.6 or not game.targets.has(body):
			thrown.erase(body)
			continue
		var way: Vector3 = thrown[body]
		body.move_and_collide(way*delta)
		var fade := exp(-delta*(4.5 if is_zero_approx(way.y) else 1.4))
		thrown[body] = Vector3(way.x*fade,fly(body,way.y,delta),way.z*fade)
	for body in struck.keys():
		struck[body] -= delta
		if struck[body]<=0:
			struck.erase(body)
	if car.freeze:
		return
	for body in game.targets.duplicate():
		# Cars settle their own blows in RoadCar.
		if not is_instance_valid(body) or body.collision_layer==0 or body.has_meta("road") or body.position.distance_to(car.position)>4.5:
			continue
		if not body in ignored:
			ignored.append(body)
			car.add_collision_exception_with(body)
			body.tree_exiting.connect(ignored.erase.bind(body))
		meet(body,delta)


# Fall back to the ground under whoever was launched, then stop lifting.
func fly(body: CharacterBody3D, up: float, delta: float) -> float:
	if is_zero_approx(up):
		return 0.0
	var under: Dictionary = game.ray(body.position+Vector3.UP*.8,body.position+Vector3.DOWN*.12,[body.get_rid(),car.get_rid(),game.player.get_rid()])
	if up<0 and not under.is_empty():
		body.position.y = under.position.y
		return 0.0
	return up-15*delta


# Send somebody through the air. Heavy beasts only slide.
func launch(body: CharacterBody3D, push: Vector3) -> void:
	var brain = body.get_node("Brain")
	thrown[body] = push*Vector3(1,0,1)*.3 if brain.bulk else push
	brain.stagger = maxi(brain.stagger,26 if brain.bulk else 48)


func meet(body: CharacterBody3D, delta: float) -> void:
	var at: Vector3 = car.to_local(body.position)
	var speed: float = car.pace()
	var brain = body.get_node("Brain")
	var room: float = .34+brain.bulk*.65
	var over := Vector2(HALF.x+room-absf(at.x),HALF.y+room+absf(speed)*delta*1.5-absf(at.z))
	if over.x<=0 or over.y<=0 or at.y>1.6 or at.y<-2.5:
		return
	# Push out through the nearest face, and mostly forward when run down.
	var way := Vector3(signf(at.x),0,0) if over.x<over.y*.6 else Vector3(signf(at.x)*.45,0,signf(at.z))
	var out: Vector3 = car.global_basis*way.normalized()
	out.y = 0
	body.move_and_collide(out*(minf(over.x,over.y)+.02))
	var hard: float = car.velocity_at(body.position).dot(out)
	if hard<2 or struck.has(body):
		return
	struck[body] = .7
	var spiked: bool = car.mounts.bumper_mount!="" and at.z>1.5
	var boost: bool = car.boost.on
	var damage := roundi((hard-1.2)*(9.0 if spiked else 4.6)*(BOOSTED if boost else 1.0))
	# A beast gives ground but is not flung, and costs the truck most of its speed.
	thrown[body] = out*(hard*1.05+1.5)*(.3 if brain.bulk else 1.0)
	brain.stagger = maxi(brain.stagger,26)
	if hard>8 and not brain.bulk:
		launch(body,thrown[body]+Vector3.UP*minf(9,hard*(.42 if boost else .28)))
	car.linear_velocity *= (.7 if boost else .45) if brain.bulk else .985 if boost else .96
	car.bumped(hard)
	game.hit = 9
	game.hurt(body,maxi(1,damage))
	# A body gone limp keeps the blow instead of folding on the spot.
	if not game.targets.has(body) and body.has_meta("rag"):
		for bone: PhysicalBone3D in body.get_meta("rag").bones.values():
			bone.linear_velocity += out*hard*.8+Vector3.UP*minf(8,hard*.4)
