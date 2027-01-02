extends Ploy

# A lurching rush in fits and starts, then a lunge along a fixed line. Sidestep the lunge and it lies open.
enum {COIL,SPRING,SPRAWL}
var mood := 0


func begin() -> void:
	weave = 1.0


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
		# Give new players a readable wind-up in the real gate prologue only.
		var gate_watch: bool = game.director.label=="raid_prologue" and game.yard.defense.attackers.has(body)
		phase(COIL,30 if gate_watch else 20)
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
		SPRAWL:
			brain.posture(Vector2(.3,.14))
			if left<=0:
				step = -1
				rest = randi_range(80,170)
				release()


func landed(on: Object) -> void:
	var caught_prey: bool = caught(on,1.15)
	var missed_gate_landing: bool = step==SPRING and not caught_prey and game.director.label=="raid_prologue" and game.yard.defense.active and game.yard.defense.attackers.has(body)
	if caught_prey:
		brain.harm(brain.eyes.prey,int(brain.spec.game_damage))
	brain.enter("patrol")
	brain.expose(1.5,34)
	phase(SPRAWL,34)
	# The original landing recording acknowledges a genuinely missed gate lunge.
	# A second landing callback is not a new SPRING, and a hit owns its own cue.
	if missed_gate_landing and is_instance_valid(game.score) and game.score.able("body.land"):
		game.score.bank.at("body.land",body.global_position,-3.0)
