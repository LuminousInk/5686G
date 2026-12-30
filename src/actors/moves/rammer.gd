extends Ploy

# A rail with a buffer on the end, and somebody to push it. It is meant for walls. It will do for you.
# Stand in front of something solid, then do not be there.
enum {BRACE,CHARGE,DAZED}
const FAST := 8.6
var way := Vector3.ZERO


func begin() -> void:
	weight = 3.0
	rhythm = 96
	rest = 120


func guard() -> void:
	var plated := flat_to(game.player.position).dot(-body.basis.z)>.3 and step!=DAZED
	if brain.open_left<=0:
		brain.open = .55 if plated else 1.0
	body.set_meta("struck_as","metal" if plated else "ichor")


func crowded(_distance: float) -> bool:
	guard()
	return false


func act(distance: float) -> bool:
	rest = maxi(0,rest-1)
	if rest==0 and brain.eyes.sees and distance>5 and distance<20 and absf(brain.eyes.spot().y-body.position.y)<1 and turn("claws",240):
		brain.enter("patrol")
		brain.show_clip("aim",true)
		brain.say("charge")
		phase(BRACE,58)
		return true
	return false


func run() -> void:
	guard()
	left -= 1
	match step:
		BRACE:
			brain.face(brain.eyes.spot(),.06)
			brain.posture(Vector2(-.1,.06),.1)
			shine(.5,Color("ff3a20"))
			if left%14==0:
				sound("dirt",.45,4)
				game.armory.vfx.burst("dirt",body.position,Vector3.UP)
			if left<=0:
				shine(0)
				way = -body.basis.z
				brain.enter("rush")
				brain.show_clip("run",false,1.5)
				phase(CHARGE,150)
		CHARGE: charge()
		DAZED:
			brain.posture(Vector2(.14,.08),.08)
			if left<=0:
				step = -1
				rest = randi_range(200,320)


func charge() -> void:
	# He steers like what he is carrying.
	way = way.slerp(flat_to(brain.eyes.spot()),.006).normalized() if way.dot(flat_to(brain.eyes.spot()))>0 else way
	brain.face(body.position+way*4,.2)
	brain.posture(Vector2(.14,.02))
	var hit: KinematicCollision3D = brain.legs.slide(way*FAST/60)
	brain.legs.settle()
	if brain.animator:
		brain.animator.speed_scale = 1.6
	if left%16==0:
		game.shake.blast(body.position,.22,14)
		game.armory.vfx.burst("dirt",body.position,Vector3.UP)
	var on: Object = hit.get_collider() if hit else null
	if caught(on,1.7):
		brain.harm(brain.eyes.prey,int(brain.spec.game_damage))
		if brain.eyes.prey==game.player:
			game.player.velocity += way*7+Vector3.UP*2.5
		game.shake.add(.6)
		stop(40,1.0)
	elif on and on.has_meta("piece") and on.has_meta("at"):
		# Whatever somebody built, he goes on through.
		game.yard.damage(on.get_meta("at"),90)
		game.shake.blast(body.position,.5,18)
	elif on is StaticBody3D:
		sound("blast",.8,3)
		game.shake.blast(body.position,.7,20)
		game.armory.vfx.burst("metal",body.position+Vector3.UP*1.2+way,-way)
		stop(130,2.0)
	elif left<=0:
		stop(60,1.4)


func stop(ticks: int, weak: float) -> void:
	release()
	brain.enter("patrol")
	brain.show_clip("pain",true,.6)
	if weak>1:
		brain.expose(weak,ticks)
	phase(DAZED,ticks)


func cancel() -> void:
	super()
	rest = maxi(rest,90)
