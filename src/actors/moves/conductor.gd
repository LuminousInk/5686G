extends "res://actors/moves/ironhide.gd"

# The Tallyman, who counts for Hephaestus. He walks in, whistles for more, stamps when crowded, and vents like the rest of them.
enum {WHISTLE=10,STAMP=11}
const WAVE := 8.0
var calls := 0
var stamp := 150
var ring: MeshInstance3D
var spread := 0.0
var stung := false
# Whatever answers the first and the second whistle.
var help := [[{"enemy_id":"skitter","count":3}],[{"enemy_id":"stalker","count":2},{"enemy_id":"skitter","count":2}]]


func begin() -> void:
	rhythm = 90
	count = 8
	pace = .6


func act(distance: float) -> bool:
	stamp = maxi(0,stamp-1)
	if ring:
		ripple()
	if calls<help.size() and int(body.get_meta("hp"))<int(brain.spec.max_hp)*[.72,.4][calls]:
		whistle()
		return true
	return super(distance)


func crowded(distance: float) -> bool:
	if not brain.eyes.sees or distance>5.2 or stamp>0 or brain.windup>0:
		return super(distance)
	brain.enter("attack")
	sound("crunch",.5,4)
	phase(STAMP,42)
	return true


func cancel() -> void:
	super()
	if ring:
		ring.queue_free()
		ring = null


func run() -> void:
	if ring:
		ripple()
	stamp = maxi(0,stamp-1)
	match step:
		WHISTLE:
			left -= 1
			brain.posture(Vector2(-.12,0))
			if left<=0:
				step = -1
		STAMP:
			left -= 1
			brain.posture(Vector2(-.16,-.08) if left>8 else Vector2(.2,.12),.12 if left>8 else .4)
			shine(.5,Color("ff3a20"))
			if left<=0:
				shine(0)
				quake()
		_: super()


func whistle() -> void:
	calls += 1
	brain.enter("patrol")
	brain.say("whistle")
	hiss(2.6)
	hiss(3.2)
	game.shake.blast(body.position,.4,40)
	if calls==2:
		# The second time he stops walking and starts hurrying.
		brain.rage = true
		haste = 1.5
		pace = 1.0
		count = 11
		gap = 7
	phase(WHISTLE,95)
	if brain.squad and brain.squad.host.has_method("reinforce"):
		brain.squad.host.reinforce(help[calls-1])


# A low wave runs out along the ground. Jump it, or be further off.
func quake() -> void:
	sound("blast",.7,8)
	game.shake.blast(body.position,.9,22)
	game.armory.vfx.burst("dirt",body.position,Vector3.UP)
	if ring:
		ring.queue_free()
	ring = Rings.make(Color("ffa04a"))
	game.add_child(ring)
	body.tree_exiting.connect(ring.queue_free)
	ring.global_position = body.position+Vector3.UP*.12
	spread = .6
	stung = false
	stamp = 260 if not brain.rage else 170
	step = -1


func ripple() -> void:
	spread += .13
	ring.scale = Vector3(spread,1,spread)
	var prey: Vector3 = brain.eyes.spot()
	var from := (prey-ring.global_position)*Vector3(1,0,1)
	if not stung and absf(from.length()-spread)<.35 and prey.y-ring.global_position.y<.25 and prey.y-ring.global_position.y>-1.5:
		stung = true
		brain.harm(brain.eyes.prey,int(brain.spec.game_damage))
	if spread>=WAVE:
		ring.queue_free()
		ring = null


func cool() -> int:
	return 120 if not brain.rage else 85
