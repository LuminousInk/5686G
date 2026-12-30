extends Node3D

# The player closes two grounding switches. Once both are down, the next
# impulse travels across the yard and opens No. 6's steam whistle.
signal contact(at: Vector3)
signal whistle
const Stand := preload("stand.gd")
const Tags := preload("plaques.gd")
const MEMORY := "brazos_return_lit"
const ENGINE := Vector3(1.09991,4.995,-12.57198)
const TRIP := 17.6
var host
var game
var bank: SoundBank
var circuit := preload("catenary.gd").new()
var plant := preload("whistle.gd").new()
var boxes := []
var relays: Array[OmniLight3D] = []
var engaged := false
var repaired := false
var returning := -1.
var charge := 0.
var line := 0.
var previous := 0
var switched := 0
var east_first := false
var primed := false
var hint_at := 0.
var calls := 0
var awarded := false


func setup(session) -> void:
	name = "FieldService"
	host = get_parent()
	game = session
	bank = game.score.bank
	for i in 2:
		var box := Stand.new()
		add_child(box)
		box.setup(self,i)
		boxes.append(box)
	add_child(circuit)
	circuit.setup(boxes[0].tap,boxes[1].tap)
	for i in [0,3,5,8]:
		var at: Vector3 = host.skyline.pendants[i]
		relays.append(Tags.lamp(self,at+Vector3.DOWN*.25,7.2,Color("ffbc78")))
	add_child(plant)
	plant.setup(host)
	whistle.connect(plant.open)
	game.story.fired.connect(remember)
	# Current Armory has no legacy contact signal; preserve original optional listener only when present.
	if game.armory.has_signal("contacted"):
		game.armory.connect("contacted",impact)
	remember("restored")


func remember(id: String) -> void:
	if id!="restored":
		return
	repaired = game.story.has(MEMORY)
	engaged = false
	returning = 10. if repaired else -1.
	switched = 2 if repaired else 0
	charge = 1. if repaired else 0.
	line = charge
	host.skyline.power_progress = charge
	plant.close()
	plant.level(charge)
	previous = 9 if repaired else 0
	primed = false
	awarded = false
	for box in boxes:
		box.reset(repaired)


func request() -> bool:
	if game.hp<=0 or game.yard.selected>=0 or not game.armory.can_aim():
		return false
	if not Thumbs.in_yard(game):
		game.notify("The storm line is at the Brazos roundhouse.")
		return false
	if engaged:
		hint()
		return true
	if host.weather.active() or (returning>=0. and returning<8.):
		game.notify("Line test complete. Let the air clear.")
		return false
	# Current Weather is the sole authority and may decline to protect its authored story storm.
	if not host.weather.begin():
		return false
	engaged = true
	primed = false
	previous = 0
	switched = 0
	east_first = false
	returning = -1.
	hint_at = 3.1
	bank.at("alarm.short",ENGINE,-5.,.83)
	for box in boxes:
		box.connected = false
	game.notify("Storm inbound. Ground both amber posts beside the turntable.")
	return true


func hint() -> void:
	if not engaged:
		return
	var wait := "Interact with both amber breaker posts."
	if game.armory.has_signal("contacted"):
		wait = "E at the amber posts or fire Ember at their panels."
	if switched==1:
		var target: Node3D = boxes[0] if not boxes[0].connected else boxes[1]
		wait = "One to go. Ground the %s breaker." % target.title().to_lower()
	elif switched==2:
		wait = "Grounded. Watch the roundhouse lights and No. 6."
	game.notify(wait)


func show_engine() -> bool:
	return returning>=0. and returning<6.8


func objective() -> Vector3:
	if switched==2:
		return plant.TERMINAL if engaged else ENGINE
	var near: int = 0 if game.player.position.x<=0. else 1
	var target: Node3D = boxes[1-near] if boxes[near].connected else boxes[near]
	return target.to_global(Vector3(0,1.32,.25))


func set_line(index: int) -> bool:
	if not engaged or index<0 or index>=boxes.size() or boxes[index].connected:
		return false
	var box = boxes[index]
	box.connected = true
	if switched==0:
		east_first = index==1
	switched += 1
	var at: Vector3 = box.to_global(Vector3(0,1.32,.25))
	bank.at("grid.breaker",at,1.,1.04 if index==0 else .96)
	contact.emit(at)
	if switched==2 and primed:
		connect_line()
	else:
		hint()
	return true


# A direct Ember strike on the copper contacts can close the relay from a distance.
func impact(body: Object, point: Vector3, _normal: Vector3, _material: String) -> void:
	if not engaged or game.weapon.id!="ember" or not body or not body.has_meta("afterstorm_circuit"):
		return
	var local: Vector3 = body.to_local(point)
	if local.y>.69 and local.y<1.91:
		set_line(body.get_meta("afterstorm_circuit"))


func connect_line() -> void:
	engaged = false
	repaired = true
	returning = 0.
	previous = 0
	bank.at("grid.toggle",Vector3(-3,1.5,-9),2.,.87)
	awarded = false
	if not game.story.has(MEMORY) and game.story.marks.size()<400 and game.story.mark(MEMORY):
		game.progress.gain(35)
		awarded = true


func tick(delta: float,clock: float,age: float,wind: Vector3) -> void:
	if engaged:
		if not primed and age>=TRIP:
			primed = true
			if switched==2:
				connect_line()
			else:
				hint()
		hint_at -= delta
		if hint_at<=0.:
			if switched<2 and game.ttl<=0 and Thumbs.in_yard(game) and game.armory.can_aim():
				hint()
			hint_at = 18. if primed else 7.
	if returning>=0.:
		var was := returning
		returning += delta
		line = smoothstep(.02,1.54,returning)
		host.skyline.power_progress = smoothstep(1.33,3.53,returning)
		var rung := floori(9.*host.skyline.power_progress)
		if rung>previous:
			var pos: Vector3 = host.skyline.pendants[rung-1]
			bank.at("grid.relay",pos,0.,.85+.034*rung)
			previous = rung
		if was<2.15 and returning>=2.15:
			bank.at("machine.press",ENGINE,0.,.68)
		if was<3.3 and returning>=3.3:
			bank.at("steam.hiss",ENGINE,0.,1.)
			whistle.emit()
		if was<3.72 and returning>=3.72:
			calls += 1
			bank.at("train.whistle",ENGINE,2.,.92)
		if was<5.16 and returning>=5.16 and game.ttl<=0:
			game.notify("Yard lights restored    +35 XP" if awarded else "Line test complete")
		if was<5.85 and returning>=5.85:
			bank.at("train.horn_far",Vector3(-61,6,-13),-6.,.88)
	else:
		line = move_toward(line,0.,delta*1.4)
		host.skyline.power_progress = move_toward(host.skyline.power_progress,0.,delta*1.8)
	var level := 1. if returning>=0. else .29*switched
	charge = move_toward(charge,level,delta*1.43)
	for box in boxes:
		box.tick(delta,clock,engaged,line)
	circuit.tick(clock,wind.length()*.108,line,east_first)
	plant.level(host.skyline.power_progress)
	plant.tick(delta)
	for i in relays.size():
		var at: float = [.04,.36,.57,.86][i]
		relays[i].light_energy = 2.1*smoothstep(at,at+.13,host.skyline.power_progress)
		relays[i].visible = relays[i].light_energy>.017
