class_name FeelSounds
extends Node

# Original synthesised combat and menu sounds. Nothing is sampled. Built on a worker thread, then replayed
# from a small pool with a little pitch spread, so no two shots land alike.
const RATE := 22050
const VOICES := 12
# Each strike: start, tone, tone level, noise level, decay, brightness, overtone.
const RECIPES := {
	"crack":[[0.0,150,.55,1.0,26,.75,.2],[.012,82,.7,.4,14,.22,0],[.05,60,.25,.3,7,.1,0]],
	"report":[[0.0,96,.9,1.0,17,.6,.1],[.015,54,.8,.6,8,.15,0]],
	"metal":[[0.0,2350,.34,.5,42,.9,.7],[.002,3710,.2,0,30,1,.6],[0.0,640,.25,.3,60,.5,.3]],
	"stone":[[0.0,410,.3,1.0,62,.55,0],[.03,900,.04,.25,36,.6,0]],
	"dirt":[[0.0,130,.6,.7,44,.16,0],[.02,90,.1,.3,22,.3,0]],
	"wood":[[0.0,330,.6,.55,58,.35,.5],[.01,520,.2,.2,70,.4,.3]],
	"blood":[[0.0,150,.5,.55,48,.14,0],[.018,95,.3,.3,34,.2,0]],
	"brass":[[0.0,4200,.3,.06,38,1,.7],[.07,4650,.16,.02,46,1,.7],[.115,4400,.08,0,60,1,.7]],
	"tick":[[0.0,1750,.5,.25,120,.8,.3]],
	"head":[[0.0,2450,.5,.2,60,.9,.6],[.045,3260,.4,.05,42,1,.5]],
	"kill":[[0.0,980,.5,.3,40,.6,.4],[.06,660,.55,.15,24,.5,.4],[.12,490,.4,.1,16,.4,.3]],
	"mag":[[0.0,820,.22,.5,70,.6,.5],[.24,300,.3,.6,50,.4,.3],[.55,540,.3,.7,60,.6,.5],[.6,1500,.14,.3,80,.8,.5]],
	"dry":[[0.0,1300,.3,.4,110,.7,.5],[.02,620,.3,.2,90,.5,.4]],
	"click":[[0.0,820,.3,.42,95,.5,.5],[.028,430,.3,.3,70,.35,.4],[.06,1500,.07,.05,120,.8,.3]],
	"move":[[0.0,2100,.2,.2,210,.7,.3],[.011,1300,.14,.1,190,.6,.3]],
	"heal":[[0.0,220,.1,.5,20,.5,0],[.12,520,.25,.2,18,.3,.2],[.22,700,.25,.1,14,.3,.2]],
	"hot":[[0.0,1400,.1,.8,7,.95,.2],[0.0,2900,.05,.2,9,1,.2]],
	"pop":[[0.0,115,.7,1.0,40,.4,0],[.05,90,.5,.7,46,.35,0]],
	"crunch":[[0.0,62,.9,1.0,12,.4,0],[.01,311,.4,.5,10,.7,.8],[.05,523,.3,.6,13,.8,.8],[.11,867,.2,.5,15,.9,.7]],
	"blast":[[0.0,46,1.0,1.0,5,.24,0],[.02,72,.6,.8,9,.5,0]]}
const LEVEL := {"tick":-9,"head":-6,"kill":-5,"click":-14,"move":-19,"brass":-17,"mag":-10,"dry":-9,"heal":-10,"crack":-4,"report":0}
static var tones := {}
var task := -1
# Plays a recording in place of a tone when there is one.
var score
var flat := []
var placed := []
var cursor := 0
var counts := {}


func _ready() -> void:
	name = "FeelSounds"
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var node: Node = AudioStreamPlayer3D.new() if i<8 else AudioStreamPlayer.new()
		add_child(node)
		if i<8:
			node.unit_size = 9
			node.max_distance = 120
			placed.append(node)
		else:
			flat.append(node)
	if tones.is_empty() and DisplayServer.get_name()!="headless":
		task = WorkerThreadPool.add_task(func(): tones.merge(bake()),false,"Combat sounds")


func _exit_tree() -> void:
	finish()


func finish() -> void:
	if task>=0:
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1


func ready_to_play() -> bool:
	if task>=0 and WorkerThreadPool.is_task_completed(task):
		finish()
	return task<0 and not tones.is_empty()


func at(id: String, point: Vector3, gain := 0.0, pitch := 1.0) -> void:
	counts[id] = counts.get(id,0)+1
	if score and score.touch(id,point,gain+Feel.live.sfx_gain):
		return
	if ready_to_play() and tones.has(id):
		var node: AudioStreamPlayer3D = placed[cursor%placed.size()]
		cursor += 1
		node.global_position = point
		begin(node,id,gain,pitch)


func cue(id: String, gain := 0.0, pitch := 1.0) -> void:
	counts[id] = counts.get(id,0)+1
	if score and score.touch(id,null,gain+Feel.live.sfx_gain):
		return
	if ready_to_play() and tones.has(id):
		var node: AudioStreamPlayer = flat[cursor%flat.size()]
		cursor += 1
		begin(node,id,gain,pitch)


func begin(node: Node, id: String, gain: float, pitch: float) -> void:
	node.stream = tones[id]
	node.volume_db = LEVEL.get(id,-6)+gain+Feel.live.sfx_gain
	node.pitch_scale = pitch*Feel.jitter()
	node.bus = "SFX" if AudioServer.get_bus_index("SFX")>=0 else "Master"
	node.play()


static func bake() -> Dictionary:
	var made := {}
	for id in RECIPES:
		made[id] = strike(RECIPES[id],id.hash())
	return made


static func strike(parts: Array, seed_value: int) -> AudioStreamWAV:
	var last := 0.0
	for hit in parts:
		last = maxf(last,hit[0]+6.0/hit[4])
	var count := int(last*RATE)
	var data := PackedFloat32Array()
	data.resize(count)
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value
	for hit in parts:
		var dull := 0.0
		var from := int(hit[0]*RATE)
		for i in range(from,count):
			var age := float(i-from)/RATE
			dull += (dice.randf_range(-1,1)-dull)*hit[5]
			var fade := exp(-age*hit[4])*minf(1,age/.0006)
			var tone: float = hit[1]*(1+.25*exp(-age*60))
			data[i] += (hit[2]*(sin(TAU*tone*age)+hit[6]*sin(TAU*tone*2.76*age)*exp(-age*hit[4]*.7))+hit[3]*dull)*fade
	var peak := .001
	for value in data:
		peak = maxf(peak,absf(value))
	var bytes := PackedByteArray()
	bytes.resize(count*2)
	for i in count:
		bytes.encode_s16(i*2,roundi(tanh(data[i]/peak*1.5)*30000*minf(1,(count-i)/300.0)))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	wave.data = bytes
	return wave
