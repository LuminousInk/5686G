extends Node3D

# Real seconds. The wind arrives ahead of the sand, followed by wet downdrafts.
# The landscape, equipment, acoustics and character step contacts all read the
# same measured state. A quiet yard incurs no cloud-wall or rain draws.
const STROKES := [
	[6.72,Vector3(94,155,-222),Vector3(63,0,-142),.48],
	[12.55,Vector3(-109,121,-118),Vector3(-40,1,-68),.78],
	[17.6,Vector3(38,111,-104),preload("../power/whistle.gd").TERMINAL,1.],
	[28.45,Vector3(101,172,-78),Vector3(38,0,-69),.79],
	[42.2,Vector3(-126,108,37),Vector3(-85,0,53),.6],
	[59.68,Vector3(105,135,165),Vector3(104,5,107),.37]]
const IDLE := Vector3(1.3,0,2.5)
const CROSSING := Vector3(4.5,0,13.5)
const DURATION := 86.
var sky
var game
var wall := preload("wall.gd").new()
var bolt := preload("discharge.gd").new()
var age := -1.
var gust := 0.
var sand := 0.
var swift := 0.
var flow := Vector3.ZERO
var strikes := 0
var run := 0
var settling := false


func setup(host) -> void:
	name = "DryLine"
	sky = host
	game = sky.game
	add_child(wall)
	wall.setup(sky)
	add_child(bolt)
	bolt.setup(sky)
	game.story.fired.connect(saved)


func active() -> bool:
	return age>=0.


func begin() -> void:
	if active():
		return
	age = 0.
	strikes = 0
	run += 1
	flow = Vector3.ZERO
	settling = false


func saved(id: String) -> void:
	if id!="restored":
		return
	clear()
	sky.wetness = 0.


func clear() -> void:
	age = -1.
	sand = 0.
	gust = 0.
	swift = 0.
	sky.wind = IDLE
	sky.front = 0.
	sky.cloud = .08
	sky.flash = 0.
	sky.rain = 0.
	wall.hide()
	bolt.reset()
	settling = sky.wetness>0.


func tick(delta: float) -> void:
	if not active():
		if settling:
			sky.wetness = move_toward(sky.wetness,0.,delta*.0063)
			settling = sky.wetness>0.
		return
	age += delta
	if game.player.global_position.length_squared()>165.*165.:
		sky.grid.remember("restored")
		saved("restored")
		return
	if age>DURATION:
		clear()
		return
	var cold := smoothstep(.4,17.4,age)
	var rear := 1.-smoothstep(51.,85.,age)
	var gusts := .78+.095*sin(age*1.37)+.085*sin(age*2.69)+.04*sin(age*6.2)
	gust = smoothstep(.2,15.,age)*(1.-smoothstep(17.,43.,age))
	sand = smoothstep(1.,6.3,age)*(1.-smoothstep(18.,26.,age))
	swift = smoothstep(19.13,24.,age)*(1.-smoothstep(48.,78.,age))
	sky.front = smoothstep(2.,15.,age)*(1.-smoothstep(17.4,25.,age))
	sky.cloud = .08+.92*cold*rear
	sky.rain = swift*(.85+.15*sin(age*.47))
	sky.wind = IDLE.lerp(CROSSING,clampf(gust+.41*swift,0.,1.))*gusts
	sky.wind.x += sin(age*.63)*gusts*gust
	flow += sky.wind*delta
	# Reservoir rises with rain rate. Evaporation is much slower than filling.
	var gain: float = .37*sky.rain*(1.-sky.wetness)-.012*(1.-sky.rain)
	sky.wetness = clampf(sky.wetness+delta*gain,0.,1.)
	while strikes<STROKES.size() and age>=STROKES[strikes][0]:
		var strike: Array = STROKES[strikes]
		bolt.strike(strike[1],strike[2],strike[3],strikes+100*run)
		strikes += 1
	if strikes<STROKES.size():
		var next: Array = STROKES[strikes]
		var until: float = next[0]-age
		if until>0. and until<.104:
			bolt.lead(next[1],next[2],strikes+100*run,until)
	bolt.tick(delta)
	wall.tick(age,sand)
