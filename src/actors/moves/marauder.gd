extends Ploy

# Jumps off the line of fire when aimed at, off a wall if one is near, and answers with a short dash.
# The dodge needs a breath and the dash ends flat-footed: shoot then.
enum {BRACE,DASH,PANT,HOP}
const DODGE := 130
var breath := 0
var way := Vector3.ZERO
var off_wall := false


func begin() -> void:
	weight = 1.5
	weave = .5
	rhythm = 60


func act(distance: float) -> bool:
	rest = maxi(0,rest-1)
	breath = maxi(0,breath-1)
	if not brain.eyes.sees:
		return false
	if breath==0 and distance>4.5 and distance<24 and (brain.clock+brain.eyes.serial)%5==0 and brain.eyes.aimed_at() and hop(distance):
		return true
	if rest==0 and distance<9.5 and distance>3 and absf(brain.eyes.spot().y-body.position.y)<1 and turn("claws",130):
		brain.enter("attack")
		sound("dirt",.45,4)
		phase(BRACE,24)
		return true
	if distance<6 and not turn("claws",60):
		return circle(7)
	return false


# Sideways on open ground. With a wall beside it, up and off that wall towards the player.
func hop(distance: float) -> bool:
	var side := flat_to(brain.eyes.spot()).cross(Vector3.UP)*(1 if randf()<.5 else -1)
	for turned in [side,-side]:
		var chest := body.position+Vector3.UP
		var wall: Dictionary = game.ray(chest,chest+turned*3.6,brain.legs.others())
		var to: Vector3 = body.position+turned*3.4
		off_wall = false
		if wall and wall.collider is StaticBody3D and wall.normal.y<.4 and distance>7:
			to = wall.position+wall.normal*.9
			to.y = body.position.y
			off_wall = true
		elif wall:
			continue
		to = brain.legs.landing(to,2)
		if to==Vector3.INF or absf(to.y-body.position.y)>1:
			continue
		breath = int(DODGE*(.6 if brain.rage else 1.0))
		brain.enter("rush")
		step = HOP
		brain.legs.leap(to,16,.75 if not off_wall else 1.5)
		return true
	return false


func run() -> void:
	left -= 1
	match step:
		BRACE:
			brain.face(brain.eyes.spot(),.1)
			brain.posture(Vector2(.2,.22),.2)
			shine(.2,Color("ff3a20"))
			if left<=0:
				shine(0)
				way = -body.basis.z
				brain.enter("rush")
				phase(DASH,40)
		DASH:
			brain.posture(Vector2(.12,.08))
			var hit: KinematicCollision3D = brain.legs.slide(way*9.5/60)
			brain.legs.settle()
			brain.legs.gait(9.5)
			var on: Object = hit.get_collider() if hit else null
			if caught(on,1.5+brain.bulk*.3):
				brain.swing()
				brain.harm(brain.eyes.prey,int(brain.spec.game_damage))
				phase(PANT,46)
			elif left<=0 or on is StaticBody3D:
				phase(PANT,60)
			if step==PANT:
				brain.expose(1.5,left)
				release()
		PANT:
			if left==44 or left==58:
				brain.enter("patrol")
			brain.posture(Vector2(.1,.12),.08)
			if left<=0:
				step = -1
				rest = randi_range(70,140)


func landed(_on: Object) -> void:
	step = -1
	if off_wall and turn("claws",120):
		# Straight off the bricks and at him.
		off_wall = false
		rest = 0
		phase(BRACE,14)
