extends Ploy

# Keeps out of the player's eye, circling for the flank, then pounces and slips away. It breaks off when shot.
enum {COIL,SPRING,SLIP}
const RING := 9.0
# Losing patience brings it in from the front in the end.
var patience := 420
var lead := 0.0


func begin() -> void:
	weave = .5
	rhythm = 80


func act(distance: float) -> bool:
	rest = maxi(0,rest-1)
	if not brain.eyes.sees or distance>RING+4:
		return false
	patience -= 1
	var hidden: bool = not brain.eyes.on_screen()
	if rest==0 and distance<RING+1.5 and distance>2.4 and (hidden or patience<=0) and turn("claws",130):
		brain.enter("attack")
		hiss(2.1)
		phase(COIL,26 if hidden else 20)
		return true
	# Pinned against something too far out to pounce: come in by the paths instead.
	if patience<=0 and distance>=RING+1.5:
		return false
	# Pick whichever way round takes it behind the player's back.
	if brain.clock%40==0:
		var right: Vector3 = game.player.basis.x
		spin = 1.0 if right.dot(body.position-brain.eyes.spot())<0 else -1.0
	return circle(RING,1.05)


func run() -> void:
	left -= 1
	match step:
		COIL:
			brain.face(brain.eyes.spot(),.16)
			brain.posture(Vector2(0,.3),.2)
			shine(.18,Color("ff3a20"))
			if left<=0:
				shine(0)
				var gap := body.position.distance_to(brain.eyes.spot())
				brain.show_clip("attack",true,.8)
				step = SPRING
				var to: Vector3 = body.position-body.basis.z*(gap+.9)
				to += ahead(int(gap*3.4),lead)
				to.y = brain.eyes.spot().y
				brain.legs.leap(to,maxi(18,int(gap*3.4)),.6)
		SLIP:
			brain.enter("rush")
			var out := -flat_to(brain.eyes.spot())
			var side := out.cross(Vector3.UP)*spin
			var hit: KinematicCollision3D = brain.legs.shift(out+side*.7,brain.spec.speed*1.35,body.position+out*4+side*3)
			if hit:
				spin = -spin
			if left<=0:
				step = -1
				rest = randi_range(70,150)
				patience = 420


func landed(on: Object) -> void:
	if caught(on,1.0):
		brain.harm(brain.eyes.prey,int(brain.spec.game_damage))
	release()
	phase(SLIP,75)


func struck(_remaining: int) -> void:
	if step==COIL:
		rest = 90
	patience += 40
