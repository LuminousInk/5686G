class_name TruckBoost
extends RefCounted

# A shove from behind on a recharging meter. It works the moment it is pressed.
const BURN := 2.7
const REFILL := 4.4
const REST := .55
const TOP := 43.0
const PUSH := 15.0
const START := .15
const SOUND := "res://archive/sfx/car.boost.ogg"
var car
var meter := 1.0
var held := false
var on := false
var wait := 0.0
var flames := []
var light := OmniLight3D.new()
var soot: CPUParticles3D
var voice := AudioStreamPlayer3D.new()


func _init(vehicle) -> void:
	car = vehicle
	# The model's own exhaust is a stack by the cab. Boost burns out of the back, where the chase camera looks.
	var tail := Node3D.new()
	tail.position = Vector3(0,.62,-2.95)
	car.add_child(tail)
	for side in [-.6,.6]:
		for row in [[.7,Color("ffd9a0"),4.0,0],[1.05,Color("ffa040"),3.0,.22],[.95,Color("ff8a2c"),2.6,.48],[.8,Color("ff6a1c"),2.2,.76],[.6,Color("ff4a10"),1.8,1.04]]:
			var flame := ShotFx.sprite(row[0],row[1],row[2])
			flame.position = Vector3(side,0,-row[3])
			flame.hide()
			tail.add_child(flame)
			flames.append(flame)
	light.light_color = Color("ff8a3c")
	light.omni_range = 6
	light.light_energy = 0
	light.position.z = -1.4
	tail.add_child(light)
	soot = VfxParts.puff(tail,8 if Picture.simple() else 16,.7,.3,1.5)
	soot.color = Color(.16,.14,.12,.5)
	soot.direction = Vector3.FORWARD
	soot.initial_velocity_min = 2
	soot.initial_velocity_max = 5
	voice.unit_size = 10
	voice.max_distance = 120
	if ResourceLoader.exists(SOUND,"AudioStream"):
		voice.stream = load(SOUND)
	car.add_child(voice)


func reset() -> void:
	held = false
	on = false
	voice.stop()


func grounded() -> int:
	var count := 0
	for wheel: TruckWheel in car.wheels:
		count += int(wheel.grounded)
	return count


func tick(delta: float) -> void:
	wait = maxf(0,wait-delta)
	var go: bool = held and car.running and car.righting<=0 and meter>(0.0 if on else START)
	if go and not on:
		car.view.jolt(.45)
		if grounded()>1 and car.pace()>-2:
			car.apply_central_impulse(car.global_basis.z*car.mass*4.5)
		if voice.stream:
			voice.play()
		car.sound.thump(.9)
	elif on and not go:
		voice.stop()
	on = go
	if not on:
		if wait==0:
			meter = minf(1,meter+delta/REFILL)
		return
	wait = REST
	meter = maxf(0,meter-delta/BURN)
	var push := PUSH*clampf((TOP-car.pace())/8,0,1)*(1.0 if grounded()>1 else .4)
	car.apply_central_force(car.global_basis.z*car.mass*push)


func draw() -> void:
	for i in flames.size():
		flames[i].visible = on
		flames[i].scale = Vector3.ONE*randf_range(.85,1.25)
	light.light_energy = randf_range(1.0,1.7) if on else 0.0
	soot.emitting = on
