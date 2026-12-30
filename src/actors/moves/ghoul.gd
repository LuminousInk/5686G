extends Ploy

# A lurching rush in fits and starts, then a lunge along a fixed line. Sidestep the lunge and it lies open.
enum {COIL,SPRING,SPRAWL}
const Lunge = preload("res://afterstorm/cast/lunge.gd")
var mood := 0
var lunge: Lunge


func begin() -> void:
	weave = 1.0
	if body.has_meta("terrain_pose"):
		lunge = body.get_meta("terrain_pose") as Lunge


func act(distance: float) -> bool:
	rest = maxi(0,rest-1)
	mood -= 1
	if mood<=0:
		mood = randi_range(22,60)
		haste = [.65,1.0,1.3,1.45].pick_random()*(1.15 if brain.rage else 1.0)
	if not brain.eyes.sees:
		return false
	if distance<6 and distance>2.6 and rest==0 and absf(brain.eyes.spot().y-body.position.y)<1.2 and turn("claws",120):
		brain.enter("attack")
		phase(COIL,20)
		if lunge:
			lunge.active = true
		sound("dirt",.6)
		return true
	if distance<5 and brain.squad and not turn("claws",60):
		return circle(5,.8)
	return false


func run() -> void:
	left -= 1
	match step:
		COIL:
			brain.face(brain.eyes.spot(),.09)
			brain.posture(Vector2(-.28,.2))
			if left<=0:
				var way := -body.basis.z
				var gap := body.position.distance_to(brain.eyes.spot())
				brain.swing()
				step = SPRING
				brain.legs.leap(body.position+way*minf(gap+.7,6),20,.35)
				if lunge:
					lunge.stride = brain.legs.jump
		SPRAWL:
			brain.posture(Vector2(.3,.14))
			if lunge:
				lunge.touch = 34-left
			if left<=0:
				step = -1
				rest = randi_range(80,170)
				if lunge:
					lunge.reset()
				release()


func landed(on: Object) -> void:
	if caught(on,1.15):
		brain.harm(brain.eyes.prey,int(brain.spec.game_damage))
	brain.enter("patrol")
	brain.expose(1.5,34)
	phase(SPRAWL,34)
	if lunge:
		lunge.touch = 0


func cancel() -> void:
	if lunge:
		lunge.reset()
	super.cancel()
