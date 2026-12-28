class_name TruckWreck
extends RefCounted

# What happens at zero hull, and the way home from anywhere: two seconds of fire, the driver thrown clear, a free tow.
const FIRE := 2.0
const TOW := 3.0
const FAR := 200.0
const BRUISE := 25
var car
var game
var burn := 0.0
var towing := 0.0
var before := 160
var still := 0.0
var smoke: CPUParticles3D
var flame: MeshInstance3D


func _init(vehicle) -> void:
	car = vehicle
	game = car.game
	smoke = VfxParts.puff(car.body,8 if Picture.simple() else 18,1.6,.5,2.4)
	smoke.position = Vector3(0,1.2,1.7)
	smoke.initial_velocity_min = 1
	smoke.initial_velocity_max = 2.6
	flame = ShotFx.sprite(1.5,Color("ff7a24"),2.8,true)
	flame.position = Vector3(0,1.35,1.7)
	flame.hide()
	car.body.add_child(flame)


func reset() -> void:
	burn = 0
	towing = 0
	before = car.hp


func tick(delta: float) -> void:
	if before>0 and car.hp==0 and car.driving and burn<=0:
		burn = FIRE
		game.notify("Hull gone   ·   Bailing out")
		car.view.jolt(1)
		car.sound.crash(1.2)
	before = car.hp
	if burn>0:
		burn -= delta
		car.apply_central_force(-car.linear_velocity*car.mass*1.4)
		if not car.driving or car.hp>0:
			burn = 0
		elif burn<=0:
			bail()
	still = still+delta if game.player.velocity.length()<.3 else 0.0
	if towing>0:
		towing -= delta
		if game.hp<=0:
			towing = 0
		elif towing<=0:
			bring_home()


func draw() -> void:
	var worn: float = float(car.hp)/car.max_hull()
	smoke.emitting = worn<.35 and (car.driving or car.hp==0 or burn>0)
	smoke.color = Color(.5,.48,.45,.35).lerp(Color(.07,.06,.055,.8),1-worn/.35)
	flame.visible = burn>0
	flame.scale = Vector3.ONE*randf_range(.8,1.5)


# Thrown clear and bruised, never killed by it.
func bail() -> void:
	burn = 0
	var spot: Vector3 = car.space.step_out()
	car.leave(spot if spot.is_finite() else car.position+Vector3.UP*2.4)
	car.linear_velocity *= .2
	if not game.invincible:
		game.hp = maxi(mini(game.hp,15),game.hp-BRUISE)
	Blast.at(game,car.global_transform*Vector3(0,.8,1),6,70,true)
	car.apply_central_impulse(Vector3.UP*car.mass*3)
	game.notify("Truck wrecked   ·   Call for a tow or repair it")


func away() -> bool:
	return Vector2(game.player.position.x,game.player.position.z).length()>FAR


# Offered on foot: beside the wreck, or anywhere far from home to someone standing still.
func offer() -> bool:
	if car.driving or towing>0 or game.hp<=0:
		return false
	return (car.hp==0 and game.player.position.distance_to(car.position)<12) or (away() and still>1.5)


func call_tow() -> bool:
	if car.driving or towing>0 or game.hp<=0:
		return false
	towing = TOW
	game.notify("Tow on its way")
	return true


# Truck and driver back at the vehicle terminal, whatever state they were in.
func bring_home() -> void:
	towing = 0
	if car.driving:
		car.leave(car.position+Vector3.UP*2)
	car.hp = maxi(car.hp,car.max_hull()/2)
	before = car.hp
	car.boost.meter = 1
	car.boost.reset()
	car.transform = Transform3D(Basis(Vector3.UP,car.HOME_YAW),car.HOME)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.settle()
	car.body.snap()
	car.seat = car.transform
	car.landed = 3
	game.player.position = car.HOME+Vector3(-.4,.05,-3)
	game.player.velocity = Vector3.ZERO
	game.corridor.refresh(game.player.position)
	game.notify("Towed home   ·   Hull patched")
	car.towed.emit()
