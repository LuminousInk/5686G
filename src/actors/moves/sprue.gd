extends Ploy

# The thin ones who run the metal. They come in zig-zags, throw what they were carrying, hop aside when aimed at,
# crouch, jump, and stand there puffing if they miss.
enum {CROUCH,SPRING,PUFF,LOB}
const DODGE := 210
var scrap := 0
var breath := 0
var hopping := false


func begin() -> void:
	weave = .8
	rhythm = 54
	scrap = randi_range(0,90)
	breath = randi_range(0,DODGE)


func act(distance: float) -> bool:
	rest = maxi(0,rest-1)
	scrap = maxi(0,scrap-1)
	breath = maxi(0,breath-1)
	if not brain.eyes.sees:
		return false
	if rest==0 and distance>3.2 and distance<7.5 and absf(brain.eyes.spot().y-body.position.y)<1.2 and turn("claws",110):
		brain.enter("attack")
		phase(CROUCH,20)
		return true
	if scrap==0 and distance>9 and distance<24 and turn("guns",70):
		brain.enter("attack")
		brain.show_clip("attack",true,.8)
		phase(LOB,30)
		return true
	if breath==0 and distance>6 and distance<26 and (brain.clock+brain.eyes.serial)%5==0 and brain.eyes.aimed_at() and hop():
		return true
	if distance<5 and rest>0:
		return circle(6,.9)
	return false


func hop() -> bool:
	var side := flat_to(brain.eyes.spot()).cross(Vector3.UP)*(1 if randf()<.5 else -1)
	for way in [side,-side]:
		if game.ray(body.position+Vector3.UP,body.position+Vector3.UP+way*3.2,brain.legs.others()):
			continue
		var to: Vector3 = brain.legs.landing(body.position+way*2.6,2)
		if to!=Vector3.INF and absf(to.y-body.position.y)<.8:
			breath = DODGE
			step = SPRING
			hopping = true
			brain.legs.leap(to,17,.35)
			return true
	return false


# A hot offcut, underarm. It can be seen coming and stepped away from.
func lob() -> void:
	var at: Vector3 = brain.eyes.spot()+Vector3.UP
	var from: Vector3 = body.position+body.basis*Vector3(.3,1.6,-.5)
	var far := from.distance_to(at)
	if brain.eyes.prey==game.player:
		at += game.player.velocity*Vector3(1,0,1)*far/17.0*randf_range(.4,1.1)
	Slugs.of(game).fire(brain,from,at,17.0,maxi(1,int(brain.spec.game_damage)-1),Color("ff7a2a"),1.4)
	sound("steel",1.5,-3)


func run() -> void:
	left -= 1
	match step:
		LOB:
			brain.face(brain.eyes.spot(),.16)
			shine(.14,Color("ff9a3c"))
			if left==9:
				lob()
			if left<=0:
				shine(0)
				step = -1
				release()
				scrap = randi_range(170,300)
		CROUCH:
			brain.face(brain.eyes.spot(),.16)
			brain.posture(Vector2(.16,.2),.2)
			shine(.16,Color("ff3a20"))
			if left<=0:
				shine(0)
				var gap := body.position.distance_to(brain.eyes.spot())
				brain.show_clip("attack",true,1.3)
				step = SPRING
				var to: Vector3 = body.position-body.basis.z*(gap+.4)
				var ticks := maxi(18,int(gap*3.6))
				to += ahead(ticks,.7)
				to.y = brain.eyes.spot().y
				brain.legs.leap(to,ticks,.45)
		PUFF:
			brain.posture(Vector2(.14,.08),.1)
			if left<=0:
				step = -1
				rest = randi_range(50,120)


func landed(on: Object) -> void:
	if hopping:
		hopping = false
		step = -1
		return
	var hit := caught(on,1.25)
	if hit:
		brain.harm(brain.eyes.prey,int(brain.spec.game_damage))
	release()
	brain.enter("patrol")
	brain.expose(1.5,46)
	phase(PUFF,30 if hit else 50)
