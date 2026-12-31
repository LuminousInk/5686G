extends GunPloy

# Holds a lane with a slow, loose stream of fire. It turns badly and runs hot after each stream: go round it, or wait it out.
enum {SPIN,STREAM,COOL}
const ROUNDS := 9
var burst := 0
var before_stream := 0


func begin() -> void:
	rhythm = 40


func act(distance: float) -> bool:
	super(distance)
	rest = maxi(0,rest-1)
	if not brain.eyes.sees or distance>brain.spec.range:
		return false
	# The slow spool can begin behind moving squadmates. Only release on
	# a clear line, and move aside if it did not open in time.
	if rest==0 and engage(240):
		before_stream = fired
		brain.enter("attack")
		sound("click",.7)
		phase(SPIN,34)
		warn(.3,Color("ffd070"))
	elif rest==0 or not line():
		return sidestep(brain.eyes.spot(),brain.spec.range*.55)
	elif distance>brain.spec.range*.55:
		return false
	else:
		brain.enter("patrol")
		brain.face(brain.eyes.spot(),.03)
	return true


func run() -> void:
	super()
	left -= 1
	if step!=COOL and not tracking():
		interrupt_stream()
		return
	var at: Vector3 = brain.eyes.contact()+Vector3.UP
	brain.face(at,.03)
	match step:
		SPIN:
			if left>0:
				warn(.3,Color("ffd070"))
			else:
				shine(0)
				burst = ROUNDS
				phase(STREAM,1)
		STREAM:
			if left>0:
				return
			# The barrel only reaches a narrow arc ahead.
			if flat_to(at).dot(-body.basis.z)>.95:
				if not shoot(at):
					interrupt_stream()
					return
				brain.show_clip("attack",true)
			burst -= 1
			left = 8
			if burst<=0:
				interrupt_stream()
		COOL:
			brain.enter("patrol")
			if left<=0:
				shine(0)
				step = -1
				rest = 50


func interrupt_stream() -> void:
	if fired==before_stream:
		break_aim()
		return
	hiss(1.7)
	brain.expose(1.5,80)
	shine(.4,Color("bfe8ff"))
	release()
	phase(COOL,80)
