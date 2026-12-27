class_name RoofGunner
extends RefCounted

# The roof gun follows the view on a smooth gimbal. Hood guns only toe in. Both heat up and share the ammo in the pack.
const SLEW := 5.2
const DIP := -.42
const RISE := .7
const TINT := Color("ffb45a")
var car
var game
var yaw := 0.0
var pitch := 0.0
var goal := Vector3.INF
var struck = null
var heat := 0.0
var jammed := false
var rest := 0.0


func _init(vehicle) -> void:
	car = vehicle
	game = car.game


func tick(delta: float) -> void:
	rest = maxf(0,rest-delta)
	if rest<1.6:
		heat = maxf(0,heat-delta*(.3 if jammed else .42))
	if jammed and heat<.3:
		jammed = false
	var want := Vector2.ZERO
	struck = null
	goal = Vector3.INF
	if car.driving:
		var line: Array = car.feel.line()
		var hit: Dictionary = game.ray(line[0],line[0]+line[1]*150,[car.get_rid(),game.player.get_rid()])
		goal = hit.get("position",line[0]+line[1]*150)
		struck = hit.get("collider")
		var way: Vector3 = (car.sockets.roof_mount.global_position.direction_to(goal)*car.global_basis).normalized()
		want = Vector2(atan2(way.x,way.z),clampf(asin(clampf(way.y,-1,1)),DIP,RISE))
	# Ease into the last few degrees so the barrel settles instead of stopping dead.
	var turn := angle_difference(yaw,want.x)
	yaw = wrapf(yaw+clampf(turn*(1-exp(-delta*16)),-SLEW*delta,SLEW*delta),-PI,PI)
	pitch += clampf((want.y-pitch)*(1-exp(-delta*16)),-SLEW*delta,SLEW*delta)
	car.sockets.roof_mount.rotation = Vector3(-pitch,yaw,0)
	var roof = car.sockets.roof_mount.get_node_or_null("LocalMount")
	if roof:
		roof.align(car.sockets.roof_mount.basis,car.sockets.roof_mount.basis)
	var hood = car.sockets.hood_mount.get_node_or_null("LocalMount")
	if hood:
		var forward: Vector3 = car.global_basis.inverse()*aim_line("hood_mount")
		hood.align(car.sockets.hood_mount.basis,Basis.looking_at(forward,Vector3.UP,true))


func victim():
	return struck if is_instance_valid(struck) else null


func aim_line(slot: String) -> Vector3:
	if slot=="roof_mount":
		return car.global_basis*Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	var way := Vector3(0,-.033,1)
	if goal.is_finite():
		var seen: Vector3 = car.sockets[slot].global_position.direction_to(goal)*car.global_basis
		if seen.z>.5:
			way = Vector3(clampf(seen.x/seen.z,-.2,.2),clampf(seen.y/seen.z,-.16,.16),1)
	return car.global_basis*way.normalized()


# The point the roof barrel covers right now, in HUD pixels.
func on_screen() -> Vector2:
	var eye: Camera3D = car.get_viewport().get_camera_3d()
	if not eye or not goal.is_finite():
		return Vector2.INF
	var base: Vector3 = car.sockets.roof_mount.global_position
	var at: Vector3 = base+aim_line("roof_mount")*maxf(4,base.distance_to(goal))
	return Vector2.INF if eye.is_position_behind(at) else eye.unproject_position(at)


func fire(slot: String) -> bool:
	if not car.driving or car.hp<=0 or not car.cooldown.has(slot) or car.cooldown[slot]>0 or not car.mounts[slot]:
		return false
	var roof := slot=="roof_mount"
	if roof and jammed:
		return false
	if not game.bag.exchange({"ammo":-1}):
		car.cooldown[slot] = 24
		game.sounds.cue("dry")
		game.notify("No ammo")
		return false
	var id: String = car.mounts[slot]
	var mod: Dictionary = car.mods[id]
	var heavy := id in ["rocket_pod","harpoon"]
	car.cooldown[slot] = int(mod.cooldown)
	rest = 2
	if roof:
		heat = minf(1,heat+int(mod.cooldown)*(.0055 if not heavy else .004))
		if heat>=1:
			jammed = true
			game.sounds.at("hot",car.sockets[slot].global_position)
	var way := aim_line(slot)
	var base: Vector3 = car.sockets[slot].global_position
	var tip := base+way*1.05
	var visual = car.sockets[slot].get_node_or_null("LocalMount")
	if visual and not visual.muzzles.is_empty():
		tip = visual.muzzle()
	var end := base+way*110
	var hit: Dictionary = game.ray(base,end,[car.get_rid(),game.player.get_rid()])
	var body = hit.get("collider")
	var at: Vector3 = hit.get("position",end)
	var vfx: WeaponVfxPool = game.armory.vfx
	var fixed: bool = body!=null and (body.is_class("Terrain3D") or (body is StaticBody3D and not body.has_meta("piece") and not body.has_meta("pickup")))
	game.audio.spatial("combat.gunshot",tip,.62 if heavy else .82)
	vfx.muzzle(car.sockets[slot],tip,TINT,2.2 if heavy else 1.5)
	vfx.shoot(tip,at,hit.get("normal",Vector3.UP),Feel.surface(body),fixed,TINT,130 if heavy else 175)
	if not heavy:
		vfx.eject(base,car.global_basis.x*randf_range(-3,-2)+Vector3.UP*randf_range(1.6,2.6)+car.linear_velocity,car.global_position.y-.5)
	car.apply_impulse(-way*(420.0 if heavy else 55.0),base-car.global_position)
	game.shake.add(.42 if heavy else .13)
	if body!=null and game.targets.has(body):
		game.armory.confirm(body,at,int(mod.damage)+(16 if game.story.has("hijack") else 0)+game.progress.bonus("vehicle_damage"))
	if id=="rocket_pod" and hit:
		boom(at,hit.normal,body)
	return true


func boom(at: Vector3, normal: Vector3, first) -> void:
	game.sounds.at("blast",at,6)
	game.shake.blast(at,.8,45)
	for kind in ["dirt","metal"]:
		game.armory.vfx.burst(kind,at,normal)
	for other in game.targets.duplicate():
		if other!=first and other.position.distance_to(at)<4:
			game.hurt(other,40)
