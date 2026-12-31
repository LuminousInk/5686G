extends Node3D

# Original two-post service gameplay, adapted to the current active yard without
# mounting unsupported historical catenary, arrester, whistle or physical bells.
# Exact original Stand and seven Grid SFX; actual current Weather owns all timing.
const Stand := preload("res://afterstorm/power/stand.gd")
const MEMORY := "brazos_return_lit"
const TRIP := 17.6
var host
var game
var bank: SoundBank
var boxes := []
var engaged := false
var repaired := false
var returning := -1.
var charge := 0.
var line := 0.
var previous := 0
var switched := 0
var last_switch := -1
var primed := false
var hint_at := 0.
var awarded := false

func setup(session) -> void:
	name="FieldService"
	host=get_parent()
	game=session
	bank=game.score.bank
	for i in 2:
		var box := Stand.new()
		add_child(box)
		box.setup(self,i)
		boxes.append(box)
	game.story.fired.connect(remember)
	remember("restored")

func remember(id: String) -> void:
	if id!="restored":return
	repaired=game.story.has(MEMORY)
	engaged=false
	returning=10. if repaired else -1.
	switched=2 if repaired else 0
	last_switch=-1
	charge=1. if repaired else 0.
	line=charge
	host.skyline.power_progress=charge
	previous=9 if repaired else 0
	primed=false
	awarded=false
	for box in boxes:box.reset(repaired)
	# Restore actual lights without replaying any cue or reward.
	host.skyline.tick()

func request() -> bool:
	if game.hp<=0 or game.yard.selected>=0 or not game.armory.can_aim():return false
	if not Thumbs.in_yard(game):
		game.notify("The storm line is at the Brazos roundhouse.")
		return false
	if engaged:
		hint()
		return true
	if returning>=0. and returning<8.:
		game.notify("Line test complete. Let the air clear.")
		return false
	if not host.weather.begin():return false
	engaged=true
	primed=false
	previous=0
	switched=0
	last_switch=-1
	returning=-1.
	hint_at=3.1
	for box in boxes:box.connected=false
	game.notify("Ground both amber posts beside the turntable. The storm remains on its own clock.")
	return true

func hint() -> void:
	if not engaged:return
	var wait := "Interact with both amber breaker posts."
	if switched==1:
		var target: Node3D=boxes[0] if not boxes[0].connected else boxes[1]
		wait="One to go. Ground the %s breaker." % target.title().to_lower()
	elif switched==2:
		wait="Grounded. Watch the roundhouse lights."
	game.notify(wait)

func set_line(index: int) -> bool:
	if not engaged or index<0 or index>=boxes.size() or boxes[index].connected:return false
	var box=boxes[index]
	box.connected=true
	switched+=1
	last_switch=index
	var at: Vector3=box.to_global(Vector3(0,1.32,.25))
	bank.at("grid.breaker",at,1.,1.04 if index==0 else .96)
	if switched==2 and primed:connect_line()
	else:hint()
	return true

func connect_line() -> void:
	engaged=false
	repaired=true
	returning=0.
	previous=0
	# The original Grid toggle is played at a real installed post, not at an
	# absent legacy locomotive/catenary fixture.
	var at: Vector3=boxes[last_switch].to_global(Vector3(0,1.32,.25))
	bank.at("grid.toggle",at,2.,.87)
	awarded=false
	if not game.story.has(MEMORY) and game.story.marks.size()<400 and game.story.mark(MEMORY):
		game.progress.gain(35)
		awarded=true

func tick(delta: float, clock: float, age: float, _wind: Vector3) -> void:
	if engaged:
		if not primed and age>=TRIP:
			primed=true
			if switched==2:connect_line()
			else:hint()
		hint_at-=delta
		if hint_at<=0.:
			if switched<2 and game.ttl<=0 and Thumbs.in_yard(game) and game.armory.can_aim():hint()
			hint_at=18. if primed else 7.
	if returning>=0.:
		var was := returning
		returning+=delta
		line=smoothstep(.02,1.54,returning)
		host.skyline.power_progress=smoothstep(1.33,3.53,returning)
		var rung := floori(9.*host.skyline.power_progress)
		if rung>previous:
			var pos: Vector3=host.to_global(host.skyline.pendants[rung-1])
			bank.at("grid.relay",pos,0.,.85+.034*rung)
			previous=rung
		if was<5.16 and returning>=5.16 and game.ttl<=0:
			game.notify("Yard lights restored    +35 XP" if awarded else "Line test complete")
	else:
		line=move_toward(line,0.,delta*1.4)
		host.skyline.power_progress=move_toward(host.skyline.power_progress,0.,delta*1.8)
	var level := 1. if returning>=0. else .29*switched
	charge=move_toward(charge,level,delta*1.43)
	for box in boxes:box.tick(delta,clock,engaged,line)
