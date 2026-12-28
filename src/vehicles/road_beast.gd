class_name RoadBeast
extends RefCounted

# A marauder or dragoon that runs down a truck: sprints alongside, leaps on, rakes the hull, falls away and comes again.
const Rig = preload("res://actors/humanoid.gd")
const TOP := {"marauder":33.0,"dragoon":29.0}
const CLAW := {"marauder":5,"dragoon":9}
const FALL := 20.0
var fight
var game
var body: CharacterBody3D
var brain
var kind := ""
var vel := Vector3.ZERO
var side := 1.0
var wait := 1.5
var leap := false
var ride := 0.0
var far := 0.0
var clip := ""


func _init(owner_fight, id: String, at: Vector3) -> void:
	fight = owner_fight
	game = fight.game
	kind = id
	body = game.spawn_enemy(id,at)
	brain = body.get_node("Brain")
	side = 1.0 if randf()>.5 else -1.0


func show(action: String, rate := 1.0) -> void:
	if clip!=action:
		clip = action
		Rig.animate(body,action,true,rate)


func leave() -> void:
	if is_instance_valid(body):
		game.targets.erase(body)
		body.queue_free()


# False once it is dead.
func tick(delta: float) -> bool:
	if not is_instance_valid(body) or not game.targets.has(body):
		return false
	wait -= delta
	if brain.stagger>0:
		# Thrown by the truck or a blast: TruckRam moves it, this only waits.
		brain.stagger -= 1
		if ride>0 or leap:
			vel = game.car.linear_velocity*.5+Vector3.UP*3
			leap = true
		ride = 0
		clip = ""
		if not leap:
			land()
			return true
	var truck = game.car
	var inside: bool = truck.driving
	var at: Vector3 = truck.position if inside else game.player.position
	var way: Vector3 = truck.linear_velocity*Vector3(1,0,1) if inside else Vector3.ZERO
	var to := at-body.position
	if ride>0:
		cling(truck,delta)
		return true
	if leap:
		vel.y -= FALL*delta
		body.position += vel*delta
		if inside and vel.y<2 and absf(to.x)<3 and Vector2(to.x,to.z).length()<2.6 and body.position.y-truck.position.y<2.6:
			leap = false
			ride = 2.2
			wait = .35
			truck.rammed(6,4)
		elif body.position.y<fight.ground(body.position)+.05 and vel.y<0:
			leap = false
			wait = randf_range(1.2,2.4)
		return true
	var top: float = TOP.get(kind,26.0)+clampf((to.length()-30)*.3,0,14)
	var ahead := way.normalized() if way.length()>4 else Vector3.ZERO
	var goal := at+way*.06+(Vector3(ahead.z,0,-ahead.x)*side*4.2 if ahead else Vector3.ZERO)
	var flat := (goal-body.position)*Vector3(1,0,1)
	var fast := minf(top,way.length()+flat.length()*1.6) if inside else 9.0
	vel = (vel*Vector3(1,0,1)).move_toward(flat.normalized()*fast,38*delta)
	if flat.length()<1 and not inside:
		vel = Vector3.ZERO
	# Step over the slope first, then slide along whatever is really in the way.
	body.position.y += .6
	var block := body.move_and_collide(vel*delta)
	if block:
		body.move_and_collide(block.get_remainder().slide(block.get_normal())*Vector3(1,0,1))
	# Outrun for good: come in again from the road behind, so a fight can always end.
	far = far+delta if to.length()>75 else 0.0
	if far>2.5 and inside:
		far = 0
		body.position = fight.behind(50)
		vel = way
	face(vel if vel.length()>2 else to)
	land()
	show("run",clampf(vel.length()/9,.7,2.6))
	var near := Vector2(to.x,to.z).length()
	if inside and near<7.5 and wait<=0 and fight.may_leap(self):
		leap = true
		show("attack")
		# Land where the roof will be, not where it is.
		var time := .5
		vel = way+(to*Vector3(1,0,1))/time+Vector3.UP*(FALL*time*.5+2.6/time)
	elif not inside and near<brain.reach and wait<=0:
		wait = 1.2
		clip = ""
		show("attack")
		game.damage(int(brain.spec.game_damage))
	return true


# On the roof: claws in, until the driver shakes it off by boosting, braking hard or sliding.
func cling(truck, delta: float) -> void:
	ride -= delta
	body.position = truck.global_transform*Vector3(0,1.95,-1.2)
	face(truck.global_basis.z)
	if wait<=0:
		wait = .65
		clip = ""
		show("attack")
		truck.rammed(3,CLAW.get(kind,8))
	var tug: Vector3 = truck.linear_velocity-truck.last_velocity
	if ride<=0 or not truck.driving or truck.boost.on or tug.length()>.6 or truck.hand and truck.linear_velocity.length()>9:
		ride = 0
		leap = true
		wait = randf_range(3,4.6)
		vel = truck.linear_velocity*.7+truck.global_basis.x*side*6+Vector3.UP*5
		side = -side


func land() -> void:
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(fight.probe(body.position+Vector3.UP*1.2,body.position-Vector3.UP*3))
	body.position.y = hit.position.y if hit else fight.ground(body.position)


func face(way: Vector3) -> void:
	if Vector2(way.x,way.z).length()>.1:
		body.rotation.y = lerp_angle(body.rotation.y,atan2(-way.x,-way.z),.2)
