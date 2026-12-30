extends RefCounted

# Mix the engine at its mounts and the road behind the rear axle. Use the same
# RPM, load, clutch and wet contacts that drive the wheels. Cross-fading by
# power keeps changes of recording from adding a second engine to the mix.
const LOOPS := ["engine.idle","engine.mid","engine.high","drive.fan","drive.spray"]
var car
var bank: SoundBank
var voices: Array[AudioStreamPlayer3D] = []
var running := false
var boosting := false
var energy := 0.
var strain := 0.
var previous := 0.
var gear := 1
var delay := 0.
var impact := 0.


func setup(vehicle, effects: SoundBank) -> void:
	car = vehicle
	bank = effects
	if bank.mute:
		return
	car.sound.layered = true
	for i in LOOPS.size():
		var voice := bank.loop_at(LOOPS[i],car.sound)
		voices.append(voice)
		if not voice:
			continue
		voice.autoplay = false
		voice.stop()
		voice.max_db = -4. if i<3 else -9.
		voice.panning_strength = .46 if i<3 else .66
		voice.unit_size = 4.6 if i<3 else 3.8
		voice.position = Vector3(.11,0,.46) if i<4 else Vector3(0,-.79,-2.3)
		voice.volume_db = -79.


func level(i: int, amplitude: float, pitch: float, delta: float) -> void:
	var voice := voices[i]
	if not voice:
		return
	var gain := amplitude*db_to_linear(Feel.live.sfx_gain)
	var amount := lerpf(voice.volume_linear,gain,1.-exp(-delta*19.))
	voice.volume_linear = maxf(.00003,amount)
	voice.pitch_scale = clampf(pitch,.62,1.87)
	if not voice.playing and amount>.003:
		voice.play()
	elif voice.playing and amount<.001:
		voice.stop()


func tick(delta: float) -> void:
	if car.running!=running:
		running = car.running
		bank.at("engine.start" if running else "engine.stop",car.global_position,-4.)
		bank.at("vehicle.door",car.global_position+car.basis.x,-4.)
		delay = .14 if running else .0
		gear = car.engine.gear
	if car.boost.on!=boosting:
		boosting = car.boost.on
		if boosting:
			bank.at("vehicle.boost",car.global_position,-5.)
	var speed: float = car.linear_velocity.length()
	impact -= delta
	if running and previous-speed>3.8 and impact<.0:
		bank.at("vehicle.crash",car.global_position,-4.)
		impact = .17
	previous = speed
	if bank.mute or (not running and energy<=0.):
		return
	delay -= delta
	energy = move_toward(energy,1. if running and delay<=0. else 0.,delta*(2.32 if running else 1.43))
	var engine: TruckEngine = car.engine
	var rpm: float = engine.rpm
	var clutch := engine.shifting<=.001
	if running and gear!=engine.gear:
		gear = engine.gear
		bank.at("drive.clutch",car.global_position,-2.,.63)
	strain = lerpf(strain,engine.load if clutch else 0.,1.-exp(-11.*delta))
	var low := 1.-smoothstep(930.,1740.,rpm)
	var high := smoothstep(1940.,2890.,rpm)
	var mid := maxf(.0,1.-low-high)
	var load := energy*(.44+.47*strain)
	var slowing := .68+.32*energy
	var pitch := slowing*clampf(.64+.00033*rpm,.85,2.38)
	level(0,load*sqrt(low),pitch,delta)
	level(1,load*sqrt(mid),pitch*.771,delta)
	level(2,load*sqrt(high),pitch*.614,delta)
	level(3,energy*(.068+.18*strain+.22*smoothstep(9.,27.,speed)),.69+.00018*rpm,delta)
	var spray := 0.
	for wheel: TruckWheel in car.wheels:
		if wheel.grounded:
			spray += .25*wheel.wet*smoothstep(.71,14.,absf(wheel.roll))
	level(4,energy*spray*.86,.79+.022*speed,delta)
	if not running and energy<=.0:
		for voice in voices:
			if voice:
				voice.volume_db = -79.
				voice.stop()
