extends Ploy

# Keeps the hounds. He stays back and whistles them in; without him they are only hungry.
enum {WHISTLE}
const RING := 12.0
var call := 100


func begin() -> void:
	rhythm = 70
	call = randi_range(60,140)


func pack() -> Array:
	return brain.squad.brains.filter(func(b): return is_instance_valid(b) and b.alive() and b.spec.id=="hound") if brain.squad else []


func act(distance: float) -> bool:
	call = maxi(0,call-1)
	if not brain.eyes.sees:
		return false
	var dogs := pack()
	if dogs.is_empty():
		# Nothing left to send. He comes himself.
		haste = maxf(haste,1.25)
		return false
	if call==0:
		brain.enter("attack")
		brain.say("whistle")
		phase(WHISTLE,44)
		return true
	return distance<RING+3 and circle(RING,.8)


func run() -> void:
	left -= 1
	brain.face(brain.eyes.spot(),.1)
	shine(.2,Color("ffc27a"))
	if left==22:
		hiss(2.9)
	if left<=0:
		shine(0)
		step = -1
		call = 420
		for dog in pack():
			dog.ploy.sent()


func cancel() -> void:
	super()
	call = maxi(call,120)
