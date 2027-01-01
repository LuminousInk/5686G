extends Ploy

# Throws a barb from range, and from the middle distance gathers for a long leap at where the player stands.
# It lands hard and stays down for a second.
enum {DRAW,GATHER,SPRING,WINDED}
const BLAST := 2.7
var mark := Vector3.INF
var focus: Node3D
var ring: MeshInstance3D
var barb := 0


func begin() -> void:
	weight = 2.0
	rhythm = 70


func act(distance: float) -> bool:
	rest = maxi(0,rest-1)
	barb = maxi(0,barb-1)
	if not brain.eyes.sees:
		return false
	if rest==0 and distance>5 and distance<14:
		mark = brain.legs.landing(brain.eyes.contact())
		if mark!=Vector3.INF and turn("claws",190):
			focus = brain.eyes.prey
			brain.enter("attack")
			brain.say("charge")
			sound("blast",1.6,-6)
			phase(GATHER,46)
			return true
	if barb==0 and distance>8 and distance<26 and turn("guns",70):
		brain.enter("attack")
		focus = brain.eyes.prey
		phase(DRAW,30)
		return true
	return false


func run() -> void:
	left -= 1
	# Once the ring locks in, the leap goes there even if the target moves.
	if (step==DRAW or (step==GATHER and left>16)) and not brain.eyes.tracks(focus):
		cancel()
		brain.enter("patrol")
		return
	match step:
		DRAW:
			brain.face(brain.eyes.contact(),.1)
			brain.posture(Vector2(-.12,0))
			shine(.35,Color("b6ff5a"))
			if left<=0:
				var from: Vector3 = body.position+Vector3.UP*1.5-body.basis.z*.9
				if body.position.distance_to(focus.position)>26 or not brain.eyes.views(focus) or not brain.eyes.clear_from(from):
					cancel()
					brain.enter("patrol")
					return
				shine(0)
				brain.swing()
				# Leads a runner a little, so changing direction beats it.
				var lead: Vector3 = game.player.velocity*Vector3(1,0,1)*.35 if brain.eyes.prey==game.player else Vector3.ZERO
				for i in ([-.09,0,.09] if brain.rage else [0]):
					Slugs.of(game).fire(brain,from,from+(brain.eyes.spot()+Vector3.UP*1.1+lead-from).rotated(Vector3.UP,i),20,roundi(brain.spec.game_damage*.6),Color("b6ff5a"),1.3)
				sound("wood",.7,2)
				barb = randi_range(130,210)
				step = -1
				release()
		GATHER:
			# The spot is fixed two thirds of the way through. Move after that.
			if left>16:
				var seen: Vector3 = brain.legs.landing(brain.eyes.contact())
				mark = seen if seen!=Vector3.INF else mark
			target(1.0-left/46.0)
			brain.face(mark,.1)
			brain.posture(Vector2(-.1,.26),.1)
			shine(.3,Color("ff3a20"))
			if left<=0:
				shine(0)
				brain.show_clip("attack2",true,.6)
				step = SPRING
				brain.legs.leap(mark,34,2.1)
		WINDED:
			brain.posture(Vector2(.16,.16),.1)
			if left<=0:
				step = -1
				rest = randi_range(150,240) if not brain.rage else 110


func landed(_on: Object) -> void:
	target(-1)
	game.shake.blast(body.position,.6,18)
	sound("blast",1.0,2)
	game.armory.vfx.burst("dirt",body.position,Vector3.UP)
	if caught(null,BLAST):
		brain.harm(brain.eyes.prey,int(brain.spec.game_damage))
	brain.enter("patrol")
	brain.expose(1.6,75)
	release()
	phase(WINDED,75)


func cancel() -> void:
	if step==DRAW:
		barb = maxi(barb,45)
	if step in [GATHER,SPRING,WINDED]:
		rest = maxi(rest,75)
	super()
	target(-1)


# A ring on the ground closes on the landing place.
func target(done: float) -> void:
	if done<0:
		if ring:
			ring.queue_free()
			ring = null
		return
	if not ring:
		ring = Rings.make(Color("ff4a24"))
		game.add_child(ring)
		body.tree_exiting.connect(ring.queue_free)
	ring.global_position = mark+Vector3.UP*.06
	ring.scale = Vector3.ONE*lerpf(BLAST*1.7,BLAST,done)
