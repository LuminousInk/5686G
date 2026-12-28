extends GunPloy

# Holds a lane with a slow, loose stream of fire. It turns badly and runs hot after each stream: go round it, or wait it out.
enum {SPIN,STREAM,COOL}
const ROUNDS := 9
var burst := 0


func begin() -> void:
	rhythm = 40


func act(distance: float) -> bool:
	super(distance)
	rest = maxi(0,rest-1)
	if not brain.eyes.sees or distance>brain.spec.range:
		return false
	if rest==0 and turn("guns",240):
		brain.enter("attack")
		shine(.3,Color("ffd070"))
		sound("click",.7)
		phase(SPIN,34)
	elif distance>brain.spec.range*.55:
		return false
	else:
		brain.enter("patrol")
		brain.face(brain.eyes.spot(),.03)
	return true


func run() -> void:
	super()
	left -= 1
	var at: Vector3 = brain.eyes.spot()+Vector3.UP
	brain.face(at,.03)
	match step:
		SPIN:
			if left<=0:
				shine(0)
				burst = ROUNDS
				phase(STREAM,1)
		STREAM:
			if left>0:
				return
			# The barrel only reaches a narrow arc ahead.
			if flat_to(at).dot(-body.basis.z)>.95:
				brain.show_clip("attack",true)
				shoot(at)
			burst -= 1
			left = 8
			if burst<=0 or not brain.eyes.sees:
				hiss(1.7)
				brain.expose(1.5,80)
				shine(.4,Color("bfe8ff"))
				release()
				phase(COOL,80)
		COOL:
			brain.enter("patrol")
			if left<=0:
				shine(0)
				step = -1
				rest = 50
