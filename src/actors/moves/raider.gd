extends GunPloy

# Cover to cover. One keeps the player's head down, others go round, and a hurt one runs.
enum {AIM,HIDE,WAIT,PEEK,RUN}
const RAISE := 26
# Ticks a rifle goes on firing at where the player was.
const KEEN := 110
var cover: Cover
var shelter := Vector3.INF
var suppress_at := Vector3.INF
var burst := 0
var hurt_once := false
var fear := 0
var seasoned := false
# How close it means to get. Every exchange brings it nearer, so a siege does not turn into a stand-off.
var want := 16.0
var bound := 0


func begin() -> void:
	can_flank = true
	rhythm = 64
	seasoned = brain.spec.id=="raider_veteran"


func act(distance: float) -> bool:
	super(distance)
	rest = maxi(0,rest-1)
	if fear>0:
		return flee()
	if role.begins_with("flank"):
		return flank(distance)
	if bound>0 and body.position.distance_to(brain.eyes.contact())>preferred():
		bound -= 1
		return false
	bound = 0
	if brain.eyes.sees and distance<=brain.spec.range:
		if rest>0:
			hide()
		elif not line():
			# Commit to the crossing. A brief loss of sight must not pull
			# us right back into the same crowd on the next sample.
			post = Cover.new(brain).peek(body.position,brain.eyes.spot()) if brain.squad else Vector3.INF
			if not post.is_finite() and crowded_flank():
				brain.say("flanking")
				return flank(distance)
			phase(PEEK,70 if post.is_finite() else 42)
			peeking()
		elif engage(130):
			aim()
		else:
			return sidestep(brain.eyes.spot(),preferred())
		return true
	# A holder can cover a reported position, never track an unseen body.
	if role=="hold" and not brain.eyes.sees and brain.squad and brain.squad.fresh<KEEN and rest==0:
		var report: Vector3 = brain.squad.known
		if body.position.distance_to(report)<brain.spec.range and turn("guns",130):
			aim(report)
			return true
	return false


func preferred() -> float:
	return maxf(want,13 if role=="hold" else 10 if seasoned else 7)


func aim(report := Vector3.INF) -> void:
	suppress_at = report
	brain.enter("attack")
	brain.swing()
	burst = 3 if seasoned or role=="hold" else 2
	phase(AIM,RAISE)
	warn(.16,Color("ffc27a"))


func cancel() -> void:
	if step in [HIDE,WAIT,PEEK]:
		post = Vector3.INF
		shelter = Vector3.INF
		cover = null
		body.set_meta("repath",0)
	super()


func hide() -> void:
	cover = Cover.new(brain) if brain.squad else null
	if cover:
		cover.want = preferred()
	shelter = Vector3.INF
	phase(HIDE,150)


func run() -> void:
	super()
	rest = maxi(0,rest-1)
	left -= 1
	match step:
		AIM: shooting()
		HIDE: hiding()
		WAIT: waiting()
		PEEK: peeking()


func shooting() -> void:
	var suppress := suppress_at.is_finite()
	if (suppress and (brain.eyes.sees or brain.squad.fresh>=KEEN)) or (not suppress and not tracking()):
		break_aim()
		return
	var at: Vector3 = (suppress_at if suppress else marked.position)+Vector3.UP
	brain.face(at)
	if left>0:
		if glint.visible:
			warn(.16,Color("ffc27a"))
		return
	if not shoot(at,suppress):
		break_aim()
		return
	shine(0)
	burst -= 1
	if burst>0:
		# The next round needs only the kick and settle at the end of the raise.
		brain.show_clip("attack",true)
		if brain.animator:
			brain.animator.seek(.17,true)
		phase(AIM,17 if seasoned else 21)
		return
	want = maxf(6,want-(2.5 if role!="hold" else 1.6))
	rest = 40 if role=="hold" else 90
	release()
	hide()


func hiding() -> void:
	brain.enter("cover")
	var from: Vector3 = brain.eyes.contact()
	if cover and shelter==Vector3.INF:
		if not cover.search(from,11):
			brain.legs.shift(-flat_to(from),brain.spec.speed*.6,from)
			return
		shelter = cover.best
		post = shelter
		if shelter!=Vector3.INF:
			body.set_meta("repath",0)
		else:
			cover = null
	if shelter==Vector3.INF:
		# Open ground: close in, or keep crossing the sights rather than stand.
		if body.position.distance_to(from)>preferred()+2:
			press()
		elif left<=0 or rest<=0:
			step = -1
		else:
			sidestep(from,preferred())
		return
	if brain.legs.go(shelter,1.2,0,.3):
		brain.say("reloading")
		phase(WAIT,randi_range(45,80) if seasoned else randi_range(70,130))
	elif left<=0:
		press()


# Get up and move forward before the next exchange.
func press() -> void:
	bound = 75
	rest = 0
	post = Vector3.INF
	step = -1


func waiting() -> void:
	brain.enter("patrol")
	var from: Vector3 = brain.eyes.contact()
	brain.face(from)
	# Cover is only cover while it works.
	if brain.eyes.sees and left>12 and brain.clock%20==0:
		left = 12
	if left>0:
		return
	if body.position.distance_to(from)>preferred()+2:
		press()
		return
	post = cover.peek(body.position,from) if cover else Vector3.INF
	phase(PEEK if post!=Vector3.INF else -1,70)


func peeking() -> void:
	brain.enter("cover")
	if left<=0 or (left<56 and line()):
		step = -1
		post = Vector3.INF
		return
	if not post.is_finite():
		sidestep(brain.eyes.contact(),preferred())
		return
	var way := (post-body.position)*Vector3(1,0,1)
	if way.length()>.15:
		brain.legs.shift(way,minf(brain.spec.speed,way.length()*60),brain.eyes.contact())
	else:
		step = -1
		post = Vector3.INF


# Squad.roles coordinates multiple raiders. A lone raider behind a crowd
# of other kinds can take the same route when no local exit is clear.
func crowded_flank() -> bool:
	if not brain.squad or role!="push" or brain.squad.now<next_flank or brain.squad.brains.size()<3:
		return false
	if brain.eyes.prey!=brain.eyes.body_of(game.player) or not brain.squad.known.is_finite():
		return false
	for mate in brain.squad.brains:
		if mate!=brain and is_instance_valid(mate) and mate.ploy.can_flank:
			return false
	return plan_flank(spin)


# Two legs: well out to the side first, then in on the shoulder.
func plan_flank(side: float) -> bool:
	if step==AIM:
		return false
	next_flank = brain.squad.now+700
	var target: Vector3 = brain.squad.known
	var out := ((body.position-target)*Vector3(1,0,1)).normalized()
	for turned in [1.7,1.35,2.1]:
		var at: Vector3 = target+out.rotated(Vector3.UP,turned*side)*11.0
		var path: PackedVector3Array = brain.squad.host.route_between(body.position,at)
		if path.size()>1 and path[-1].distance_to(at)<2.5 and Cover.length(path)<48:
			role = "flank_left" if side>0 else "flank_right"
			post = path[-1]
			step = -1
			left = 0
			return true
	return false


func steady() -> bool:
	return fear==0


func flank(distance: float) -> bool:
	if post==Vector3.INF:
		role = "push"
		return false
	brain.enter("cover")
	left += 1
	if brain.legs.go(post,1.25,0,1.0) or left>600 or (left>90 and distance<5 and line()):
		role = "push"
		post = Vector3.INF
		rest = 0
		left = 0
	return true


func struck(remaining: int) -> void:
	if remaining<int(brain.spec.max_hp)*.45 and not hurt_once:
		hurt_once = true
		fall_back(200)
		brain.say("fall_back")
	elif step==WAIT:
		left = mini(left,8)


func fall_back(ticks: int) -> void:
	fear = ticks
	cancel()
	role = "push"
	cover = Cover.new(brain) if brain.squad else null
	shelter = Vector3.INF
	post = Vector3.INF


func flee() -> bool:
	fear -= 1
	var from: Vector3 = brain.eyes.contact()
	brain.enter("cover")
	if cover and shelter==Vector3.INF:
		if cover.search(from,18,true):
			shelter = cover.best if cover.best!=Vector3.INF else home
			post = shelter
			body.set_meta("repath",0)
		return true
	if not cover or brain.legs.go(shelter,1.35,0,.4):
		brain.enter("patrol")
		brain.face(from)
		# Found at once: turn and fight.
		if brain.eyes.sees and fear<120:
			fear = 0
	if fear<=0:
		post = Vector3.INF
		rest = 0
	return true
