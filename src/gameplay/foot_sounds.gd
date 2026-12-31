class_name FootSounds
extends Node

# The player's own body: boots on whatever is under them, cloth and gear, and breath when it is earned.
# Boots are called by the controller's stride, the same count that dips the head, so the two can never drift apart.
var game
var bank: SoundBank
var breath := 0.0
var under := ""
var left := false


func _init(session, book: SoundBank) -> void:
	name = "FootSounds"
	game = session
	bank = book
	session.player.footfall.connect(step)
	session.player.landed.connect(land)
	session.player.jumped.connect(func(): bank.play("gear.cloth",4,.9))


func ground() -> String:
	var at: Vector3 = game.player.global_position
	var hit: Dictionary = game.ray(at+Vector3.UP*.3,at+Vector3.DOWN*.6,[game.player.get_rid()])
	return YardSurfaces.ground(hit.get("collider"),hit.get("position",at),hit.get("normal",Vector3.UP))


func step(pace: float) -> void:
	if game.car.driving:
		return
	left = not left
	under = ground()
	var hard := clampf(pace/FPSController.SPRINT,0,1)
	var gain := lerpf(-3,4,hard)-(7.0 if game.player.crouched else 0.0)
	# One boot is always a touch heavier than the other.
	bank.play(YardSurfaces.FEET.get(under,"step.dirt"),gain+(0.0 if left else -.9),lerpf(.94,1.04,hard)*(1.0 if left else 1.025))
	if hard>.8 or left:
		bank.play("gear.cloth",lerpf(-4,4,hard),lerpf(.9,1.1,hard))
	if hard>.8 and left:
		bank.play("gear.rattle",-2)


func land(speed: float) -> void:
	if game.car.driving or speed<1.5:
		return
	under = ground()
	var hard := clampf((speed-1.5)/6.0,0,1)
	bank.play(YardSurfaces.FEET.get(under,"step.dirt"),lerpf(-4,5,hard),.92)
	if speed>3:
		bank.play("body.land",lerpf(-9,3,hard))
		bank.play("gear.rattle",lerpf(-3,4,hard))


func _process(delta: float) -> void:
	# Score stays alive during dialogue/menu pauses; do not spend or queue
	# the player's gameplay breathing cooldown while the world is stopped.
	if get_tree().paused:
		return
	breath -= delta
	var effort: float = game.player.effort
	if breath>0 or effort<.3 or game.hp<=0 or game.car.driving:
		return
	breath = lerpf(1.7,.74,effort)
	bank.play("breath.hard" if effort>.55 else "breath.slow",lerpf(-9,3,smoothstep(.3,1.0,effort)),lerpf(.94,1.04,effort))
