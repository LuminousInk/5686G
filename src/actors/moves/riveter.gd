extends "res://actors/moves/ironhide.gd"

# A rivet gun on a gas bottle. It does not need to see you: it hoses the place you were so the others can walk up.
# Then the bottle freezes over and it has to stop.
const KEEN := 200
var stand_off := 12.0


func begin() -> void:
	rhythm = 74
	count = 14
	gap = 5
	stand_off = randf_range(10,15)


func act(distance: float) -> bool:
	if super(distance):
		return true
	if rest>0:
		return false if distance>stand_off else stand()
	var fresh: int = brain.squad.fresh if brain.squad else 999
	if not brain.eyes.sees and fresh<KEEN and distance<brain.spec.range and distance>6 and turn("guns",220):
		brain.enter("attack")
		brain.say("flanking")
		phase(RAISE,30)
		return true
	return distance<stand_off and brain.eyes.sees and stand()


func advance() -> void:
	brain.face(brain.eyes.spot(),.05)
	if brain.animator:
		brain.animator.speed_scale = .2


# A stream, not a marksman: it wanders across the target and back.
func slug() -> void:
	var from := muzzle()
	var at: Vector3 = brain.eyes.spot() if brain.eyes.sees or not brain.squad else brain.squad.known
	at += Vector3.UP*1.05
	var far := from.distance_to(at)
	if brain.eyes.sees and brain.eyes.prey==game.player:
		at += game.player.velocity*Vector3(1,0,1)*far/24.0*randf_range(.2,1.0)
	var side := from.direction_to(at).cross(Vector3.UP)
	at += side*sin(burst*.9)*far*.045+Vector3(0,randf_range(-.02,.03)*far,0)
	since_shot = 0
	Slugs.of(game).fire(brain,from,at,24.0,int(brain.spec.game_damage),Color("ffd27a"),.7)
	brain.cooldown = 4
	brain.bang(1.5)
	brain.flash_until = 2


func cool() -> int:
	return 130
