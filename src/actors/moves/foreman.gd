extends Ploy

# Runs the shift from under his own flag. The horn puts heart into everyone near him, so shoot him while he blows it.
# When he falls the rest remember they are not paid for this.
enum {HORN}
const EVERY := 560
const NEAR := 20.0
const SPOIL := 34
var horn := 160
var taken := 0
var last := 0
var ring: MeshInstance3D


func begin() -> void:
	weight = 2.0
	rhythm = 86
	last = int(brain.spec.max_hp)


func crew() -> Array:
	return brain.squad.brains.filter(func(b): return is_instance_valid(b) and b!=brain and b.alive() and b.actor.visible and b.actor.position.distance_to(body.position)<NEAR) if brain.squad else []


func act(distance: float) -> bool:
	horn = maxi(0,horn-1)
	if horn==0 and distance>3.5 and crew().size()>0:
		brain.enter("patrol")
		brain.show_clip("aim",true)
		brain.say("whistle")
		taken = 0
		if game.score:
			game.score.bank.at("vehicle.horn",body.position+Vector3.UP*2,3,.5)
		phase(HORN,72)
		return true
	# He lets the others go first.
	return brain.eyes.sees and distance<11 and distance>4 and crew().size()>1 and circle(10,.7)


func run() -> void:
	left -= 1
	brain.face(brain.eyes.spot(),.05)
	shine(.42,Color("ffc27a"))
	if not ring:
		ring = Rings.make(Color("ffb040"))
		game.add_child(ring)
		body.tree_exiting.connect(ring.queue_free)
	ring.global_position = body.position+Vector3.UP*.1
	ring.scale = Vector3.ONE*lerpf(6,1,left/72.0)
	if left<=0:
		for mate in crew():
			mate.ploy.cheer(400)
		horn = EVERY
		clear()
		step = -1


func struck(remaining: int) -> void:
	taken += last-remaining
	last = remaining
	if step==HORN and taken>=SPOIL:
		horn = EVERY/2
		clear()
		brain.reel(54)
		brain.expose(1.5,54)


func clear() -> void:
	shine(0)
	if ring:
		ring.queue_free()
		ring = null


func cancel() -> void:
	super()
	clear()
