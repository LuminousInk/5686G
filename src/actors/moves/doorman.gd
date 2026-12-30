extends Ploy

# Carries a boxcar door and walks behind it. Shots from the front ring off it until it gives way.
# Get round him, wait for him to swing, or keep hitting the door.
const DOOR := 130
const SHARE := .15
var door := DOOR
var last := 0
var up := true


func begin() -> void:
	weight = 1.5
	rhythm = 84
	last = int(brain.spec.max_hp)
	guard()


# The door covers a wide wedge ahead of him, and nothing while his arm is out.
func guard() -> void:
	if door<=0:
		return
	var way := flat_to(game.player.position)
	up = brain.windup<0 and brain.stagger<=0 and way.dot(-body.basis.z)>.35
	if brain.open_left<=0:
		brain.open = SHARE if up else 1.0
	body.set_meta("struck_as","metal" if up else "ichor")


func crowded(_distance: float) -> bool:
	guard()
	return false


func act(distance: float) -> bool:
	# Shoulder to the door: he keeps it between himself and the gun, however slowly.
	if door>0 and brain.eyes.sees and distance<14:
		pace = .85
		brain.face(brain.eyes.spot(),.05)
	else:
		pace = 1.0
	return false


func struck(remaining: int) -> void:
	var took := last-remaining
	last = remaining
	if door<=0 or not up:
		return
	door -= maxi(6,roundi(took/SHARE))
	sound("metal",.55,3)
	if door<=0:
		drop()


func drop() -> void:
	up = false
	brain.open = 1.0
	body.set_meta("struck_as","ichor")
	Gear.shed(body,"Door",-body.basis.z*1.4)
	sound("steel",.5,4)
	enrage()
	haste = 1.55
	brain.reel.call_deferred(46)


func cancel() -> void:
	super()
	if door>0 and brain.actor.get_meta("state","")=="dead":
		door = 0
		Gear.shed(body,"Door",-body.basis.z*.9)
