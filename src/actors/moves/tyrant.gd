extends Ploy

# Roars, then commits to a charge it cannot steer. Step aside and let it find a wall: it reels, wide open.
# Half dead it stops being careful.
enum {ROAR,PAW,CHARGE,SKID,DAZED}
const SPEED := 10.5
const RUN := 21.0
var way := Vector3.ZERO
var focus: Node3D
var gone := 0.0
var roared := false
var hit_once := false


func begin() -> void:
	weight = 2.0
	rhythm = 60


func act(distance: float) -> bool:
	rest = maxi(0,rest-1)
	if not brain.eyes.sees:
		return false
	if not roared and distance<26:
		roar()
		return true
	if rest==0 and distance>5.5 and distance<17 and absf(brain.eyes.spot().y-body.position.y)<1.2 and open_ground() and turn("claws",260):
		brain.enter("attack")
		focus = brain.eyes.prey
		brain.say("charge")
		sound("dirt",.4,6)
		phase(PAW,34 if brain.rage else 48)
		return true
	return false


func open_ground() -> bool:
	return brain.eyes.clear(body.position+Vector3.UP*.8,brain.eyes.prey,.8)


func roar() -> void:
	roared = true
	brain.enter("attack")
	brain.show_clip("pain1",true,.45)
	sound("blast",.55,6)
	sound("crunch",.4,4)
	game.shake.blast(body.position,.7,30)
	phase(ROAR,80)


func enrage() -> void:
	if brain.rage:
		return
	super()
	haste = 1.35
	rhythm = 40
	brain.say("enrage")
	shine(.8,Color("ff2a10"))
	if step<0:
		roar()


func struck(remaining: int) -> void:
	if remaining<=int(brain.spec.max_hp)/2 and not brain.rage:
		enrage()


func cancel() -> void:
	if step in [PAW,CHARGE,SKID,DAZED]:
		rest = maxi(rest,70)
	super()


func run() -> void:
	left -= 1
	match step:
		ROAR:
			brain.face(brain.eyes.contact(),.05)
			brain.posture(Vector2(-.2,-.05),.08)
			if left<=0:
				step = -1
		PAW:
			# It lines up, then sets its feet. The last third of a second is yours.
			if left>14:
				if not brain.eyes.tracks(focus):
					cancel()
					brain.enter("patrol")
					return
				brain.face(brain.eyes.contact(),.1)
			brain.posture(Vector2(.22,.14),.1)
			if left%16==0:
				sound("dirt",.5,3)
				game.armory.vfx.burst("dirt",body.position-body.basis.z*.8,Vector3.UP)
			if left<=0:
				way = -body.basis.z
				gone = 0
				hit_once = false
				brain.enter("rush")
				phase(CHARGE,200)
		CHARGE: charge()
		SKID:
			brain.posture(Vector2(-.1,.05))
			brain.legs.slide(way*SPEED/60*left/40.0)
			brain.legs.settle()
			if left<=0:
				done(70)
		DAZED:
			brain.posture(Vector2(.24,.12),.08)
			if left<=0:
				done(120)


func done(wait: int) -> void:
	step = -1
	rest = wait+randi_range(60,150)
	release()


func charge() -> void:
	brain.posture(Vector2(.18,.06))
	var pace: float = SPEED*(1.15 if brain.rage else 1.0)*minf(1,.35+gone*.2)
	var before := body.position
	var hit: KinematicCollision3D = brain.legs.slide(way*pace/60)
	# Somebody from the yard crossing its line is not a wall. It goes by them.
	if hit and hit.get_collider() is Person:
		body.add_collision_exception_with(hit.get_collider())
		hit = null
	brain.legs.settle()
	brain.legs.gait(pace)
	if brain.clock%9==0:
		sound("dirt",.55,4)
		game.shake.blast(body.position,.16,14)
	gone += pace/60
	if not hit_once and caught(hit.get_collider() if hit else null,1.75):
		hit_once = true
		brain.harm(brain.eyes.prey,roundi(brain.spec.game_damage*1.4))
		game.shake.add(.6)
		if brain.eyes.prey==game.car:
			game.car.linear_velocity += way*4
			return crash()
		toss()
	if hit and hit.get_collider() is StaticBody3D and before.distance_to(body.position)<pace/60*.45:
		var wall: Object = hit.get_collider()
		if wall.has_meta("piece") and wall.has_meta("at"):
			game.yard.damage(wall.get_meta("at"),int(brain.spec.game_damage)*4)
		return crash()
	if gone>=RUN or left<=0:
		brain.show_clip("stand")
		phase(SKID,40)


# Head first into something that did not move.
func crash() -> void:
	brain.enter("stagger")
	brain.show_clip("pain1",true,.35)
	sound("crunch",.6,6)
	game.shake.blast(body.position,.8,24)
	game.armory.vfx.burst("stone",body.position+way*1.2+Vector3.UP*1.4,-way)
	brain.expose(2.0,115)
	phase(DAZED,115)


func toss() -> void:
	if brain.eyes.prey!=game.player or game.invincible:
		return
	game.player.velocity.y = 3.2
	var side := way.cross(Vector3.UP)
	side *= signf(side.dot(game.player.position-body.position)+.001)
	for i in 6:
		game.player.move_and_collide((side+way*.4)*.16)
