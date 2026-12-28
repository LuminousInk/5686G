class_name RoadCar
extends CharacterBody3D

# One enemy vehicle. Arcade motion on real ground: it grips, slides, jumps crests, trades blows by weight and tumbles when it dies.
signal died(car: RoadCar)

const FALL := 15.0
const PROBE := .95
var game
var fight
var kind := ""
var spec: Dictionary
var half: Vector2
var mind: RoadMind
var look: RoadLook
var vel := Vector3.ZERO
var yaw := 0.0
var spin := 0.0
var steer := 0.0
var throttle := 0.0
var surge := 0.0
var loose := 0.0
var up := Vector3.UP
var grounded := true
var floor_y := 0.0
var dead := false
var age := 0.0
var tumble := Vector3.ZERO
var bruise := 0.0
var landed := false


static func make(owner_fight, id: String, record: Dictionary, at: Vector3, heading: float) -> RoadCar:
	var body := RoadCar.new()
	body.fight = owner_fight
	body.game = owner_fight.game
	body.kind = id
	body.spec = record
	body.half = Vector2(record.half[0],record.half[1])
	body.name = "Road"+id.capitalize()
	body.set_meta("enemy","road_"+id)
	body.set_meta("hp",int(record.hp))
	body.set_meta("road",true)
	body.set_meta("state","chase")
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	# The skirts clear kerbs and rocks. Only what stands taller than a wheel stops a car.
	shape.shape.size = Vector3(body.half.x*1.9,record.height-.7,body.half.y*1.95)
	shape.position.y = .7+shape.shape.size.y*.5
	body.add_child(shape)
	body.position = at
	body.yaw = heading
	body.rotation.y = heading
	body.floor_y = at.y
	return body


func _ready() -> void:
	var brain := preload("res://vehicles/road_brain.gd").new()
	brain.name = "Brain"
	brain.car = self
	brain.spec = game.enemies[get_meta("enemy")]
	add_child(brain)
	look = RoadLook.new()
	add_child(look)
	look.setup(self)
	mind = RoadMind.new(self)
	add_collision_exception_with(game.player)
	add_collision_exception_with(game.car)
	game.car.add_collision_exception_with(self)
	game.targets.append(self)


func nose() -> Vector3:
	return Vector3(sin(yaw),0,cos(yaw))


func pace() -> float:
	return vel.dot(nose())


func health() -> float:
	return float(get_meta("hp"))/spec.hp


func _physics_process(delta: float) -> void:
	bruise = maxf(0,bruise-delta)
	if dead:
		RoadWreck.tick(self,delta)
		return
	mind.think(delta)
	drive(delta)
	travel(delta)
	var truck = game.car
	if absf(truck.position.y-position.y)<2.2:
		contact(truck,delta)
	run_over()
	pose(delta)


# Throttle and steering in, a velocity that lags the nose out. That lag is the drift.
func drive(delta: float) -> void:
	loose = maxf(0,loose-delta)
	var ahead := nose()
	var side := Vector3(ahead.z,0,-ahead.x)
	var speed := vel.dot(ahead)
	var slide := vel.dot(side)
	var fall := vel.y
	if grounded:
		var top: float = spec.top+surge
		if throttle*speed<0:
			speed = move_toward(speed,0,26*absf(throttle)*delta)
		elif throttle!=0:
			var room := clampf(1-absf(speed)/(top if throttle>0 else 9.0),0,1)
			speed += throttle*(spec.push+surge*.5)*minf(1,room*3)*delta*(.35 if loose>0 else 1.0)
		speed *= exp(-delta*.05)
		slide *= exp(-delta*(1.3 if loose>0 else 6.5))
		vel = ahead*speed+side*slide
		vel.y = fall
	# Quick hands at walking pace, only what the tyres can hold at speed.
	var turn: float = minf(2.5,spec.grip/maxf(absf(speed),4))*clampf(absf(speed)/4,0,1)*signf(speed)
	var hand := (1.0 if grounded else .15)*(.3 if loose>0 else 1.0)
	yaw = wrapf(yaw+(steer*turn*hand+spin)*delta,-PI,PI)
	spin *= exp(-delta*(2.2 if loose>0 else 5.0))


func travel(delta: float) -> void:
	var flat := Vector3(vel.x,0,vel.z)*delta
	var block := move_and_collide(flat)
	if block:
		scrape(block)
	settle(delta)


# Walls and wrecks: keep what runs along them, bounce a little off the rest.
func scrape(block: KinematicCollision3D) -> void:
	var normal := block.get_normal()
	if normal.y>.55:
		position.y += .12
		return
	normal = (normal*Vector3(1,0,1)).normalized()
	var into := -vel.dot(normal)
	if into<=0:
		return
	vel += normal*into*1.25
	move_and_collide(block.get_remainder().slide(normal))
	if into>7 and bruise==0:
		bruise = .6
		loose = .4
		spin += randf_range(-1,1)*into*.12
		look.clang(block.get_position(),into)
		game.hurt(self,roundi(minf(40,(into-6)*2)))


# Ground under four corners. Where no ground is streamed in, the relief itself answers.
func settle(delta: float) -> void:
	var ahead := nose()*half.y*.62
	var side := Vector3(ahead.z,0,-ahead.x).normalized()*half.x*.7
	var feet := [foot(position+ahead+side),foot(position+ahead-side),foot(position-ahead+side),foot(position-ahead-side)]
	var ground: float = (feet[0].y+feet[1].y+feet[2].y+feet[3].y)*.25
	var tilt: Vector3 = (feet[0]+feet[1]-feet[2]-feet[3]).cross(feet[0]+feet[2]-feet[1]-feet[3]).normalized()
	if tilt.y<0:
		tilt = -tilt
	if tilt.y<.4:
		tilt = Vector3.UP
	floor_y = ground
	vel.y -= FALL*delta
	position.y += vel.y*delta
	var climb := -(tilt.x*vel.x+tilt.z*vel.z)/tilt.y
	var gap := position.y-ground
	# Follow small dips, fly off real crests.
	if gap<=0 or (grounded and vel.y<3 and gap<.1+pace()*.004):
		var hard := climb-vel.y
		if not grounded and hard>6:
			look.dust(hard)
		position.y = maxf(ground,position.y-6*delta) if gap>0 else minf(ground,position.y+maxf(.12,-gap*.5))
		vel.y = maxf(climb,0) if gap<=0 else minf(climb,0)
		grounded = true
	else:
		grounded = false
	up = up.slerp(tilt if grounded else Vector3.UP,1-exp(-delta*(11 if grounded else 1.5))).normalized()


func foot(at: Vector3) -> Vector3:
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(fight.probe(at+Vector3.UP*PROBE,at-Vector3.UP*3.2))
	if hit and hit.normal.y>.35:
		return hit.position
	return Vector3(at.x,minf(fight.ground(at),at.y+PROBE),at.z)


func pose(delta: float) -> void:
	var ahead := nose().slide(up).normalized()
	basis = Basis(up.cross(ahead).normalized(),up,ahead).orthonormalized()
	velocity = vel
	look.tick(delta)


# Two cars meet as boxes with weight. Whoever brought the speed deals the damage.
func contact(truck, delta: float) -> void:
	var hit := RoadHit.meet(truck.global_position,truck.global_rotation.y,Vector2(1.05,2.8),position,yaw,half)
	if hit.is_empty():
		return
	var way: Vector3 = hit.way
	move_and_collide(way*minf(hit.depth,.5))
	var theirs: float = truck.linear_velocity.dot(way)
	var mine := -vel.dot(way)
	var blow := RoadHit.bounce(truck.linear_velocity,truck.mass,vel,spec.mass,way)
	var hard: float = blow[1]
	if hard<=0:
		return
	vel += blow[0]
	var arm: Vector3 = hit.point-position
	spin += clampf(arm.cross(blow[0]).y*.28,-3.2,3.2)
	# The player feels a shove, never a wall.
	if not truck.freeze:
		truck.apply_impulse(-way*blow[2]*(.25 if truck.boost.on else .5),(hit.point-truck.global_position)*Vector3(.5,0,.5))
	if hard<2.2 or bruise>0:
		return
	bruise = .45
	look.clang(hit.point,hard)
	var boosted: bool = truck.boost.on
	# Each side is charged only for the share of the closing speed it brought.
	var share := maxf(theirs,0)/maxf(maxf(theirs,0)+maxf(mine,0),.1)
	var given := maxf(0,hard*share-1.5)*(TruckRam.BOOSTED if boosted else 1.0)*4.6
	if truck.mounts.bumper_mount and truck.to_local(hit.point).z>1.5:
		given *= 1.6
	# Being shoved hurts too, even when both were moving.
	given = maxf(given,hard*2.0*(2.0 if boosted else 1.0))
	if boosted or hard>12:
		loose = .9
		vel += way*hard*.35+Vector3.UP*minf(6,hard*.35)
		grounded = false
	else:
		loose = .35
	if truck.driving or truck.linear_velocity.length()>3:
		truck.rammed(hard,minf(32,maxf(0,hard*(1-share)-1)*spec.ram))
	mind.struck(hard)
	game.hit = 9
	game.hurt(self,roundi(given))


# Somebody on foot in the way.
func run_over() -> void:
	if game.car.driving or bruise>0 or game.hp<=0:
		return
	var at: Vector3 = to_local(game.player.position)
	if absf(at.x)>half.x+.35 or absf(at.z)>half.y+.35 or at.y>1.6 or at.y<-1.6 or absf(pace())<4:
		return
	bruise = 1.0
	game.damage(roundi(minf(absf(pace())*1.3*spec.ram,34)))
	game.shake.add(1.0)
	var side := Vector3(basis.x.x,0,basis.x.z).normalized()*signf(at.x if at.x!=0 else 1.0)
	game.player.move_and_collide(side*(half.x+.8-absf(at.x)))
	mind.struck(8)


func shove(push: Vector3) -> void:
	vel += push*1500/spec.mass
	spin += randf_range(-1.6,1.6)
	loose = .8
	grounded = false


func wounded(remaining: int) -> void:
	HitReact.flash(self,look,remaining<=0)
	if remaining<=0 and not dead:
		die()


func die() -> void:
	dead = true
	age = 0
	set_meta("state","dead")
	collision_layer = 0
	collision_mask = 0
	vel += Vector3.UP*randf_range(6,8.5)
	tumble = Vector3(randf_range(2,4)*(1 if randf()>.5 else -1),randf_range(-2,2),randf_range(2.5,5)*(1 if randf()>.5 else -1))
	look.burst()
	Blast.at(game,position+Vector3.UP*.8,6.5,55,true,self)
	died.emit(self)
