extends Ploy

# Comes in a swarm on a zigzag and jumps for the face. One good shot stops it, best while it squats.
enum {SQUAT,SPRING,TUMBLE}


func begin() -> void:
	weave = 1.5
	weight = .75
	rhythm = 70


func act(distance: float) -> bool:
	rest = maxi(0,rest-1)
	if not brain.eyes.sees:
		return false
	if distance<6.5 and distance>2 and rest==0 and turn("claws",80):
		brain.enter("attack")
		phase(SQUAT,18)
		sound("click",1.7)
		return true
	if distance<4.5 and (rest>0 or not turn("claws",50)):
		# A recovered leap can seek a turn; a recovering one only circles.
		if rest>0:
			release()
		return circle(5.5)
	return false


func run() -> void:
	left -= 1
	match step:
		SQUAT:
			brain.face(brain.eyes.spot(),.2)
			brain.posture(Vector2(0,.34),.25)
			shine(.14,Color("ff3a20"))
			if left<=0:
				shine(0)
				brain.posture(Vector2(0,-.1),1)
				var gap := body.position.distance_to(brain.eyes.spot())
				var to: Vector3 = body.position-body.basis.z*(gap+1.2)
				to.y = brain.eyes.spot().y
				step = SPRING
				brain.show_clip("attack",true,3)
				brain.legs.leap(to,22,.85)
		TUMBLE:
			if left<=0:
				step = -1
				rest = randi_range(60,130)
				release()


func landed(on: Object) -> void:
	if on==brain.eyes.prey or caught(on,.7):
		brain.harm(brain.eyes.prey,int(brain.spec.game_damage))
	brain.enter("patrol")
	phase(TUMBLE,30)
