class_name RoadMind
extends RefCounted

# How an enemy driver thinks: catch up, sit alongside and shoot, slam in, peel off, come again. Boosting at one makes it swerve.
const ROUNDS := 5
const RANGE := 36.0
var car: RoadCar
var game
var fight
var mode := "chase"
var left := 0.0
var beat := 0
var side := 1.0
var stuck := 0.0
# Seconds at a standstill, whatever the reason. Nobody sits still in a chase.
var still := 0.0
var back := 0.0
var tries := 0
var lost := 0.0
var want := 0.0
var swerve := 0.0
var feel := 0
var rounds := 0
var pause := 0.0
var weave := randf()*TAU
# The prey this tick: where, how fast, which way it is going and what is to its left.
var at := Vector3.ZERO
var way := Vector3.ZERO
var ahead := Vector3.BACK
var across := Vector3.RIGHT
var pace := 0.0


func _init(owner_car: RoadCar) -> void:
	car = owner_car
	game = car.game
	fight = car.fight
	side = 1.0 if randf()>.5 else -1.0
	pause = randf_range(.6,1.6)
	feel = randi()%3


func enter(next: String, seconds: float) -> void:
	if mode=="ram" and fight.charging==car:
		fight.charging = null
	mode = next
	left = seconds
	car.set_meta("state",next)


# After a blow it always backs off, so hits come one at a time and the player gets air.
func struck(_hard: float) -> void:
	if mode!="dodge":
		side = signf((car.position-at).dot(across)) if absf((car.position-at).dot(across))>.5 else side
		enter("break",randf_range(1.6,2.8))


func study() -> void:
	var truck = game.car
	var inside: bool = truck.driving
	at = truck.position if inside else game.player.position
	way = (truck.linear_velocity if inside else game.player.velocity)*Vector3(1,0,1)
	pace = way.length()
	ahead = way/pace if pace>5 else (truck.global_basis.z*Vector3(1,0,1)).normalized() if inside else Vector3(at.x-car.position.x,0,at.z-car.position.z).normalized()
	across = Vector3(ahead.z,0,-ahead.x)


func think(delta: float) -> void:
	study()
	left -= delta
	weave += delta*1.7
	var to := at-car.position
	to.y = 0
	var dist := to.length()
	car.surge = clampf((dist-32)*.3,0,16)
	if not fight.live or game.hp<=0:
		# Nobody left to chase: drift off up the road.
		steer_to(car.position+car.nose()*30,14)
		return
	if frighten(to,dist):
		enter("dodge",.9)
	match mode:
		"dodge": dodge(to)
		"break": peel()
		"flank","shadow": alongside()
		"ram": slam(to,dist)
		_: chase(dist)
	shoot(dist,delta)
	unstick(dist,delta)


# A truck coming in on full boost is the one thing they respect.
func frighten(to: Vector3, dist: float) -> bool:
	if mode=="dodge" or not game.car.boost.on or not game.car.driving or dist>26 or car.kind=="rammer":
		return false
	return ahead.dot(-to/maxf(dist,.1))>.9 and pace-car.vel.dot(ahead)>3


func dodge(to: Vector3) -> void:
	var off := signf(-to.dot(across))
	steer_to(car.position+(ahead+across*(off if off!=0 else side)*1.3)*20,pace+4)
	if left<=0:
		enter("break",1.4)


func peel() -> void:
	steer_to(at+across*side*20-ahead*8+ahead*maxf(pace*.6,6),maxf(pace*.86,13))
	if left<=0:
		side = -side if randf()>.4 else side
		enter("chase",9)


func chase(dist: float) -> void:
	if pace<5:
		circle(dist)
		return
	var gap := (car.position-at).dot(ahead)
	steer_to(at+way*.5-ahead*7+across*side*(5+sin(weave)*1.5),pace+clampf((dist-9)*.8,-5,18))
	if dist<17 or (gap>-6 and gap<14 and dist<26):
		var plan: Array = car.spec.style
		var next: String = plan[beat%plan.size()]
		beat += 1
		if next=="ram" and not fight.may_charge(car):
			next = "flank"
		enter(next,4.5 if next=="ram" else randf_range(3.2,5.5))


# Standing prey is ringed and charged in turn.
func circle(dist: float) -> void:
	var out := car.position-at
	out.y = 0
	var ring := out.normalized().rotated(Vector3.UP,.75*side)*(15.0+car.half.y)
	steer_to(at+ring,17.0 if dist<40 else 28.0)
	if left<6 and dist<30 and fight.may_charge(car):
		enter("ram",4.5)
	elif left<=0:
		left = randf_range(7,10)


func alongside() -> void:
	var wide := (4.4 if mode=="flank" else 8.5)+car.half.x+sin(weave)*.8
	var hold := 0.0 if mode=="flank" else -5.0
	var gap := (car.position-at).dot(ahead)
	var over := (car.position-at).dot(across)
	if absf(over)>1.5 and signf(over)!=side and gap>-6:
		side = signf(over)
	steer_to(at+ahead*(gap+13)+across*side*wide,pace+clampf((hold-gap)*1.1,-12,13))
	if pace<4 or absf(gap)>30:
		enter("chase",9)
	elif left<=0:
		if car.spec.ram>=1 and fight.may_charge(car) and randf()<.6:
			enter("ram",3)
		else:
			enter("break",randf_range(1.2,2.2))


# Line up beside the truck first, then turn in hard with everything.
func slam(to: Vector3, dist: float) -> void:
	var gap := (car.position-at).dot(ahead)
	var over := (car.position-at).dot(across)
	if pace<5:
		steer_to(at+way*.3,maxf(18,car.spec.top*.75))
	elif gap<-5.5 or gap>9:
		steer_to(at+ahead*(gap+15)+across*side*6.5,pace+clampf(-gap*1.4,-12,15))
		left = maxf(left,.8) if lost<4 else left
	else:
		side = signf(over) if over!=0 else side
		steer_to(at+way*.32+ahead*3,pace+clampf(2-gap*.6,-2,8))
	if left<=0 or dist>45:
		enter("break",1.2)


# Turn toward a point at a wanted speed, minding walls, friends and the fact that tight turns need slow wheels.
func steer_to(goal: Vector3, speed: float) -> void:
	for other in fight.cars:
		if other!=car and is_instance_valid(other) and not other.dead:
			var off: Vector3 = car.position-other.position
			if off.length()<7.5:
				goal += off.normalized()*(7.5-off.length())*1.6
	var bend := wrapf(atan2(goal.x-car.position.x,goal.z-car.position.z)-car.yaw,-PI,PI)
	feel += 1
	if feel%3==0:
		whiskers()
	bend += swerve
	want = minf(speed,lerpf(60,9,smoothstep(.45,1.5,absf(bend))))
	if absf(swerve)>.5:
		want = minf(want,16)
	car.steer = move_toward(car.steer,clampf(bend*2.4,-1,1),.14)
	car.throttle = clampf((want-car.pace())/3,-1,1)


func whiskers() -> void:
	var reach := clampf(absf(car.pace())*.75,7,26)
	var eye := car.position+car.up*.85
	var open := []
	for turn: float in [0.0,.24,-.24]:
		var line := (car.nose().rotated(Vector3.UP,turn)).slide(car.up).normalized()
		var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(fight.probe(eye,eye+line*reach))
		open.append(eye.distance_to(hit.position)/reach if hit and hit.normal.y<.6 else 1.0)
	var aim := 0.0
	if open.min()<1:
		var turn := 1.0 if open[1]>open[2] else -1.0 if open[2]>open[1] else side
		aim = turn*(1.25-minf(open[0],minf(open[1],open[2])))
	swerve = lerpf(swerve,aim,.5)


func shoot(dist: float, delta: float) -> void:
	pause -= delta
	if car.spec.bullet<=0 or car.loose>0 or pause>0:
		return
	if rounds==0:
		if dist>RANGE or not fight.may_shoot(car):
			pause = .3
			return
		rounds = ROUNDS
	var chest := at+Vector3.UP*1.2
	car.look.aim(chest)
	var from := car.look.muzzle()
	var prey = game.car if game.car.driving else game.player
	rounds -= 1
	pause = .09 if rounds else randf_range(1.3,2.2)
	var seen: Dictionary = game.ray(from,chest,[car.get_rid()])
	if seen and seen.collider!=prey:
		rounds = 0
		return
	# Speed is armour: a fast truck is a hard target.
	var hit := randf()<clampf(.62-dist*.008-pace*.007,.12,.6)*(.6 if game.car.boost.on else 1.0)
	var miss := Vector3(randf_range(-1.6,1.6),randf_range(-.9,1.2),randf_range(-1.6,1.6))
	car.look.shoot(chest+(miss*.4 if hit else miss.normalized()*2.2+way*.05),hit)
	if hit:
		game.damage(int(car.spec.bullet))
		if game.car.driving:
			game.car.view.jolt(.1)


# Wedged cars back out. Hopeless or outrun ones rejoin from the road behind, out of sight.
func unstick(dist: float, delta: float) -> void:
	still = still+delta if absf(car.pace())<1.5 else 0.0
	if still>1.9:
		still = 0
		stuck = 0
		back = 0
		tries += 1
		var free := (at-car.position)*Vector3(1,0,1)
		car.vel = (free.normalized() if free.length()>.5 else car.basis.z)*10+Vector3.UP*7
		car.grounded = false
	if back>0:
		back -= delta
		car.throttle = -1
		car.steer = -side
		# Come out of it pointing somewhere else.
		swerve = side*1.6
		return
	stuck = stuck+delta if want>4 and absf(car.pace())<1.6 and car.loose<=0 else maxf(0,stuck-delta*2)
	if stuck>.9:
		stuck = 0
		back = 1.2
		tries += 1
		side = -side
		if tries%2==0:
			# Backing out did not do it: bounce clear, toward the prey and up.
			back = 0
			var out := (at-car.position)*Vector3(1,0,1)
			car.vel = out.normalized()*9+Vector3.UP*6
			car.grounded = false
	elif car.pace()>9:
		tries = 0
	lost = lost+delta if dist>95 else 0.0
	if (tries>2 or lost>2.5) and fight.rejoin(car):
		tries = 0
		lost = 0
		enter("chase",9)
