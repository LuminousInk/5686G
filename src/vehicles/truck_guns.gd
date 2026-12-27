class_name TruckGuns
extends RefCounted

# Mounted weapons. The roof gun swings to where the driver looks; the hood guns only toe in.
const TURN := 2.4
const DIP := -.24
const RISE := .7
const SLEW := 4.6
var car
var game
var yaw := 0.0
var pitch := 0.0
var goal := Vector3.INF
var kick := 0.0
var held := 0.0
var fx := {}


func _init(vehicle) -> void:
	car = vehicle
	game = car.game


func fit() -> void:
	for slot in ["roof_mount","hood_mount"]:
		if fx.has(slot):
			continue
		var show := ShotFx.new()
		car.add_child(show)
		show.top_level = true
		var tip := Visuals.pivot(car.sockets[slot],"Tip",Vector3(0,.02,1.24))
		show.arm(tip,Color("ffb45a"))
		fx[slot] = show


func busy() -> bool:
	return held>0


func armed() -> bool:
	return car.mounts.roof_mount!="" or car.mounts.hood_mount!=""


# Local direction from a mount to the aim point.
func toward(from: Vector3) -> Vector3:
	return (from.direction_to(goal)*car.global_basis).normalized()


func tick(delta: float) -> void:
	held = maxf(0,held-delta)
	kick = move_toward(kick,0,delta*6)
	for id in fx:
		fx[id].tick(delta)
	if not car.driving or not armed():
		goal = Vector3.INF
	else:
		seek()
	var want := Vector2.ZERO
	if goal.is_finite():
		var way := toward(mount("roof_mount"))
		want = Vector2(clampf(atan2(way.x,way.z),-TURN,TURN),clampf(asin(clampf(way.y,-1,1)),DIP,RISE))
	yaw = move_toward(yaw,want.x,SLEW*delta)
	pitch = move_toward(pitch,want.y,SLEW*delta)
	car.body.roof.rotation.y = yaw
	car.body.pitch.rotation.x = -pitch
	car.sockets.roof_mount.position.z = -kick*.07


func seek() -> void:
	var line: Array = car.view.line()
	var eye: Vector3 = line[0]
	var way: Vector3 = line[1]
	var skip := [car.get_rid(),game.player.get_rid()]
	goal = game.ray(eye,eye+way*140,skip).get("position",eye+way*140)
	# Thumbs and a bouncing truck are coarse. Settle on a hostile close to the line that the gun can see.
	var best := .105 if Front.touch else .06
	for body in game.targets:
		if not is_instance_valid(body) or not body.visible:
			continue
		var chest: Vector3 = body.global_position+Vector3.UP*1.05
		var off := way.angle_to(eye.direction_to(chest))
		if off<best and mount("roof_mount").distance_to(chest)<95 and game.ray(mount("roof_mount"),chest,skip).get("collider")==body:
			best = off
			goal = chest


func mount(slot: String) -> Vector3:
	return car.body.muzzle(car.body.pitch if slot=="roof_mount" else car.sockets[slot],0)


func fire(slot: String) -> bool:
	if not car.driving or car.hp<=0 or not car.cooldown.has(slot) or car.cooldown[slot]>0 or not car.mounts[slot]:
		return false
	if not game.bag.exchange({"ammo":-1}):
		return false
	var id: String = car.mounts[slot]
	var mod: Dictionary = car.mods[id]
	car.cooldown[slot] = int(mod.cooldown)
	held = 2
	var way := Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	if slot=="hood_mount":
		way = toward(mount(slot)) if goal.is_finite() else Vector3.BACK
		way = Vector3(clampf(way.x/maxf(way.z,.1),-.22,.22),clampf(way.y/maxf(way.z,.1),-.16,.2),1).normalized()
	way = car.global_basis*way
	var base := mount(slot)
	var tip := base+way*1.24
	var end := tip+way*110
	var hit: Dictionary = game.ray(base,end,[car.get_rid(),game.player.get_rid()])
	game.audio.spatial("combat.gunshot",tip)
	fx[slot].fire(tip,hit.get("position",end),true)
	kick = 1
	var weight := 700.0 if id in ["rocket_pod","harpoon"] else 90.0
	car.apply_impulse(-way*weight,base-car.global_position)
	car.view.jolt(.32 if weight>100 else .14)
	if hit and game.targets.has(hit.collider):
		game.hurt(hit.collider,int(mod.damage)+game.progress.bonus("vehicle_damage"))
		game.hit = 9
	if hit and id=="rocket_pod":
		for other in game.targets.duplicate():
			if other!=hit.collider and other.position.distance_to(hit.position)<4:
				game.hurt(other,40)
	return true
