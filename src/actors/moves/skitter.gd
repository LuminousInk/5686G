extends Ploy

# Comes in a swarm on a zigzag and jumps for the face. One good shot stops it, best while it squats.
enum {SQUAT,SPRING,TUMBLE}
# Reuse bounded read-only motion probes; no collision exception or body mutation.
var probe_params := PhysicsTestMotionParameters3D.new()
var probe_result := PhysicsTestMotionResult3D.new()
var last_probe := -60
var squad_blocked := false


func begin() -> void:
	weave = 1.5
	weight = .75
	rhythm = 70


func act(distance: float) -> bool:
	rest = maxi(0,rest-1)
	if not brain.eyes.sees:
		return false
	if distance<6.5 and distance>2 and rest==0:
		# Do not queue a leap through a currently blocking squadmate. The
		# actual flight still collides normally, including moving bodies.
		if brain.spec.id=="skitter" and blocked_by_squad():
			release()
			return circle(5.5)
		if turn("claws",80):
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


# Check a bounded prefix of the same arc using the actual body's shape and masks.
# Only an ordinary terminating collision with an enlisted squadmate causes a
# sidestep. Static/civilian/target contact and the eventual flight are untouched.
func blocked_by_squad() -> bool:
	if not brain.squad or brain.squad.rids.size()<2 or not is_instance_valid(brain.eyes.prey):
		return false
	if brain.clock-last_probe<6:
		return squad_blocked
	last_probe=brain.clock
	squad_blocked=false
	var origin:=body.global_position
	var prey:Node3D=brain.eyes.prey
	var line:Vector3=(prey.global_position-origin)*Vector3(1,0,1)
	if line.length_squared()<.0001:
		return false
	var end:Vector3=origin+line.normalized()*(origin.distance_to(prey.global_position)+1.2)
	end.y=prey.global_position.y
	var prior:=origin
	# The observed obstruction begins within the opening 1–13 leap ticks.
	# Test the first 13 of the original 22 steps, at most once every six ticks.
	for i in range(1,14):
		var t:=float(i)/22.0
		var at:=origin.lerp(end,t)+Vector3.UP*4.0*.85*t*(1.0-t)
		probe_params.from=Transform3D(body.global_basis,prior)
		probe_params.motion=at-prior
		if PhysicsServer3D.body_test_motion(body.get_rid(),probe_params,probe_result):
			var mate:bool=brain.squad.rids.has(probe_result.get_collider_rid())
			if mate and not (probe_result.get_collision_normal().y>.6 and t<.5):
				squad_blocked=true
			# Never predict through a real first obstruction.
			break
		prior=at
	return squad_blocked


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
