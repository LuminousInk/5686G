class_name TruckSound
extends Node3D

# Five loops mixed from the engine, tyres and air. The tones are built once on a worker thread.
const LOOPS := ["low","high","gravel","skid","wind"]
static var tones := {}
var car
var loops := {}
var hits: AudioStreamPlayer3D
var thud: AudioStreamPlayer3D
var task := -1
var wait := 0.0
var level := 0.0


func setup(vehicle) -> void:
	car = vehicle
	name = "Sound"
	car.add_child(self)
	position = Vector3(0,1,.8)
	# Share the established Effects/World path even when the vehicle is built before Score.
	SoundBank.make_buses()
	for id in LOOPS:
		loops[id] = speaker(9)
	hits = speaker(12)
	thud = speaker(9)
	if tones.is_empty() and DisplayServer.get_name()!="headless":
		task = WorkerThreadPool.add_task(func(): tones.merge(TruckTones.bake()),false,"Truck sound")


func speaker(size: float) -> AudioStreamPlayer3D:
	var node := AudioStreamPlayer3D.new()
	node.unit_size = size
	node.max_distance = 90
	node.volume_db = -80
	node.bus = "World"
	node.attenuation_filter_cutoff_hz = 9000
	add_child(node)
	return node


func finish() -> void:
	if task>=0:
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1


func _exit_tree() -> void:
	finish()


func play(node: AudioStreamPlayer3D, id: String, volume: float, pitch: float) -> void:
	if tones.has(id) and volume>.02:
		node.stream = tones[id]
		node.volume_db = linear_to_db(minf(volume,1.4))
		node.pitch_scale = pitch
		node.play()


func thump(amount: float) -> void:
	if wait<=0:
		wait = .12
		play(thud,"thump",amount,randf_range(.85,1.1))


# One real recorded contact at the current cab. If the old optional
# source is missing, the established synthesized collision fallback stays.
func recorded_contact(id: String, amount := 1.0, pitch := 1.0) -> bool:
	if not is_instance_valid(car) or not is_instance_valid(car.game.score) or not car.game.score.able(id):
		return false
	car.game.score.bank.at(id,global_position,linear_to_db(clampf(amount,.03,1.3)),pitch)
	return true


func door() -> void:
	recorded_contact("vehicle.door")


func crash(amount: float) -> void:
	var pitch := randf_range(.8,1.15)
	if not recorded_contact("vehicle.crash",amount,pitch):
		play(hits,"crash",amount,pitch)


func mix(id: String, volume: float, pitch: float) -> void:
	var node: AudioStreamPlayer3D = loops[id]
	if volume<.012:
		if node.playing:
			node.stop()
		return
	node.volume_db = linear_to_db(volume)
	node.pitch_scale = clampf(pitch,.25,4)
	if not node.playing:
		node.stream = tones[id]
		node.play(randf()*.4)


func tick(delta: float) -> void:
	wait -= delta
	if task>=0:
		if not WorkerThreadPool.is_task_completed(task):
			return
		finish()
	if tones.is_empty():
		return
	level = move_toward(level,1.0 if car.running else 0.0,delta*(2.5 if car.running else 1.6))
	if level==0 and car.freeze:
		for id in LOOPS:
			mix(id,0,1)
		return
	var engine: TruckEngine = car.engine
	var speed: float = absf(car.pace())
	var high := smoothstep(1500,2700,engine.rpm)
	var strain := .34+.66*engine.load
	# Dying revs when the driver steps out.
	var fall := lerpf(.45,1,level)
	mix("low",level*sqrt(1-high)*strain*.75,engine.rpm/TruckTones.LOW_RPM*fall)
	mix("high",level*sqrt(high)*strain*.7,engine.rpm/TruckTones.HIGH_RPM*fall)
	var slide := 0.0
	var loose := 0.0
	var firm := 0.0
	for wheel: TruckWheel in car.wheels:
		if wheel.grounded:
			var soft: float = car.spec.surfaces[wheel.surface].loose
			slide += clampf(wheel.slip/7,0,1)*(1-soft)*.4
			loose += soft*(clampf(speed/22,0,1)+clampf(wheel.slip/6,0,1))*.22
			firm += .25*(1-soft)
	mix("skid",clampf(slide,0,.6),.8+clampf(speed/40,0,.5))
	mix("gravel",clampf(loose,0,.8),.7+speed*.018)
	mix("wind",clampf((speed-6)/60,0,.4)+firm*clampf(speed/90,0,.3),.7+speed*.02)
