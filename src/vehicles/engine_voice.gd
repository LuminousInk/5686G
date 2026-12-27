class_name EngineVoice
extends Node3D

# Layered engine, tyres and air. Two engine loops cross over with revs; lifting off cracks the exhaust.
const LOOPS := ["low","high","gravel","skid","wind"]
const GEARS := [0.0,7.5,14.0,21.0,30.0]
static var tones := {}
var car
var loops := {}
var task := -1
var level := 0.0
var rpm := 800.0
var gear := 1
var load := 0.0
var shift := 0.0


func setup(vehicle) -> void:
	car = vehicle
	name = "EngineVoice"
	car.add_child(self)
	position = Vector3(0,.6,1.2)
	for id in LOOPS:
		var node := AudioStreamPlayer3D.new()
		node.unit_size = 9
		node.max_distance = 90
		node.volume_db = -80
		node.attenuation_filter_cutoff_hz = 9000
		node.bus = "SFX"
		add_child(node)
		loops[id] = node
	if tones.is_empty() and DisplayServer.get_name()!="headless":
		task = WorkerThreadPool.add_task(func(): tones.merge(TruckTones.bake()),false,"Truck sound")


func _exit_tree() -> void:
	if task>=0:
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1


# A simple four-speed box, only for the ear.
func turn_over(delta: float) -> void:
	var speed: float = absf(car.feel.pace())
	var before := gear
	while gear<4 and speed>GEARS[gear]+.6:
		gear += 1
	while gear>1 and speed<GEARS[gear-1]-1.4:
		gear -= 1
	if gear!=before:
		shift = .16
		if gear>before and load>.7:
			pop(.5)
	shift = maxf(0,shift-delta)
	var share := clampf((speed-GEARS[gear-1]*.45)/(GEARS[gear]*1.03-GEARS[gear-1]*.45),0,1)
	var push: float = absf(car.drive_axis.y) if car.driving else 0.0
	var want := lerpf(850,4100,share)+push*380*(1-share)
	if car.feel.slip>.3 and push>0:
		want += 500*car.feel.slip
	rpm = lerpf(rpm,want*(.8 if shift>0 else 1.0),1-exp(-delta*9))
	var was := load
	load = lerpf(load,push if shift<=0 else 0.0,1-exp(-delta*12))
	if was>.55 and push==0 and rpm>2500 and load<.55:
		pop(.9)


func pop(chance: float) -> void:
	for i in 3:
		if randf()<chance*(1-i*.25):
			get_tree().create_timer(.05+i*randf_range(.06,.12)).timeout.connect(func():
				if is_instance_valid(car) and car.driving:
					car.game.sounds.at("pop",car.to_global(Vector3(-.7,.1,-2)),-4))


func mix(id: String, volume: float, pitch: float) -> void:
	var node: AudioStreamPlayer3D = loops[id]
	if volume<.012:
		if node.playing:
			node.stop()
		return
	node.volume_db = linear_to_db(volume)+Feel.live.sfx_gain
	node.pitch_scale = clampf(pitch,.25,4)
	if not node.playing:
		node.stream = tones[id]
		node.play(randf()*.4)


func tick(delta: float) -> void:
	if task>=0:
		if not WorkerThreadPool.is_task_completed(task):
			return
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1
	level = move_toward(level,1.0 if car.driving and car.hp>0 else 0.0,delta*(2.5 if car.driving else 1.6))
	turn_over(delta)
	# The friend-playtest host runs its own engine loop. Two at once would fight.
	var host := get_tree().current_scene
	if tones.is_empty() or (host and "engine" in host):
		return
	if level==0:
		for id in LOOPS:
			mix(id,0,1)
		return
	var speed: float = absf(car.feel.pace())
	var high := smoothstep(1500,2800,rpm)
	var strain := .36+.64*load
	var soft := 1.0 if car.feel.surface=="dirt" else .5 if car.feel.surface=="yard" else 0.0
	mix("low",level*sqrt(1-high)*strain*.75,rpm/TruckTones.LOW_RPM)
	mix("high",level*sqrt(high)*strain*.7,rpm/TruckTones.HIGH_RPM)
	mix("skid",level*clampf(car.feel.slip*(1-soft)*.8,0,.6),.8+clampf(speed/40,0,.5))
	mix("gravel",level*soft*clampf(speed/24+car.feel.slip*.5,0,.75),.7+speed*.018)
	mix("wind",level*clampf((speed-6)/60,0,.4),.7+speed*.02)
