extends Node3D

# Optional exact original Afterstorm gear-change sound only. The live truck
# remains sole owner of its engine, controls and continuous sound layers.
const Original := preload("res://afterstorm/audio/grid_effects_current.gd")
const ID := "drive.clutch"
const PATHS := ["res://afterstorm/audio/drive_clutch_1.ogg","res://afterstorm/audio/drive_clutch_2.ogg"]
const PINS := [{"bytes":11284,"git_blob":"66d626c3a1d9c3331ab2c3e636b73afcc397b0b5"},{"bytes":9732,"git_blob":"869e757077a5f25f85c51226db2f616ef5410820"}]
var car
var player: AudioStreamPlayer3D
var bank: SoundBank
var clips: Array[AudioStream] = []
var checked := false
var source_ready := false
var last_gear := 0
var was_running := false
var observed_changes := 0
var plays := 0

func _init(vehicle) -> void:
	car = vehicle
	name = "AfterstormClutchPresentation"

func exact_setup() -> bool:
	if checked:return source_ready
	if not is_instance_valid(car.game.score) or not is_instance_valid(car.game.score.bank):return false
	checked = true
	bank = car.game.score.bank
	# The original ID is missing today. Do not override a future current cue.
	if bank.has(ID):return false
	for i in PATHS.size():
		var path: String = PATHS[i]
		var pin: Dictionary = PINS[i]
		if not ResourceLoader.exists(path,"AudioStream"):return false
		var bytes := FileAccess.get_file_as_bytes(path)
		if bytes.size()!=pin.bytes or Original.git_blob(bytes)!=pin.git_blob:return false
		var clip := load(path) as AudioStream
		if not clip or clip.get_length()<=0.:return false
		clips.append(clip)
	if clips.size()!=2:return false
	player = AudioStreamPlayer3D.new()
	player.name = "ClutchOneShot"
	player.unit_size = 4.
	player.max_distance = 25.
	player.attenuation_filter_cutoff_hz = 9000.
	player.bus = "SFX"
	add_child(player)
	source_ready = true
	return true

func observe() -> void:
	var running: bool = car.running and car.driving
	var gear: int = car.engine.gear
	var changed: bool = was_running and running and gear!=last_gear and car.engine.shifting>0.
	last_gear = gear
	was_running = running
	if not exact_setup():return
	if not running:
		if player.playing:player.stop()
		return
	if not changed:return
	observed_changes += 1
	# Audio is deliberately deterministic here: no global gameplay RNG draw.
	if bank.mute:return
	player.stream = clips[(observed_changes-1)%clips.size()]
	player.volume_db = -16.+Feel.live.sfx_gain
	player.pitch_scale = .63
	player.play()
	plays += 1
