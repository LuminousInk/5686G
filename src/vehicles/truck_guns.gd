class_name TruckGuns
extends RefCounted

# Mounted weapons. The roof gun swings to where the driver looks; the hood guns only toe in.
# They never run dry. Firing heats them, and a gun run to red must cool before it speaks again.
const TURN := 2.9
const DIP := -.24
const RISE := .7
const SLEW := 6.5
const COOL := .55
const PAUSE := .3
const REOPEN := .3
var car
var game
var yaw := 0.0
var pitch := 0.0
var goal := Vector3.INF
# The hostile under the sight, for the HUD and the bomb's lead.
var mark: CharacterBody3D
var kick := 0.0
var recoil := Vector2.ZERO
var held := 0.0
var fx := {}
var heat := {"roof_mount":0.0,"hood_mount":0.0}
var rest := {"roof_mount":0.0,"hood_mount":0.0}
var jammed := {"roof_mount":false,"hood_mount":false}


func _init(vehicle) -> void:
	car = vehicle
	game = car.game


func fit() -> void:
	for slot in heat:
		if fx.has(slot):
			continue
		var show := ShotFx.new()
		car.add_child(show)
		show.top_level = true
		var tip := Visuals.pivot(car.sockets[slot],"Tip",Vector3(0,.02,1.24))
		show.arm(tip,Color("ffb45a"))
		fx[slot] = show


func reset() -> void:
	for slot in heat:
		heat[slot] = 0.0
		jammed[slot] = false
	mark = null


func busy() -> bool:
	return held>0


func armed() -> bool:
	return car.mounts.roof_mount!="" or car.mounts.hood_mount!=""


# Local direction from a mount to the aim point.
func toward(from: Vector3) -> Vector3:
	return (from.direction_to(goal)*car.global_basis).normalized()


func tick(delta: float) -> void:
	held = maxf(0,held-delta)
	recoil.x = move_toward(recoil.x,0,delta*6)
	recoil.y = move_toward(recoil.y,0,delta*7)
	kick = maxf(recoil.x,recoil.y)
	for slot in heat:
		rest[slot] = maxf(0,rest[slot]-delta)
		if rest[slot]==0:
			heat[slot] = maxf(0,heat[slot]-delta*COOL)
		if jammed[slot] and heat[slot]<=REOPEN:
			jammed[slot] = false
	for id in fx:
		fx[id].tick(delta)
	mark = null
	if not car.driving:
		goal = Vector3.INF
	else:
		seek()
	var want := Vector2.ZERO
	if goal.is_finite() and armed():
		var way := toward(mount("roof_mount"))
		want = Vector2(clampf(atan2(way.x,way.z),-TURN,TURN),clampf(asin(clampf(way.y,-1,1)),DIP,RISE))
	yaw = move_toward(yaw,want.x,SLEW*delta)
	pitch = move_toward(pitch,want.y,SLEW*delta)
	car.body.roof.rotation.y = yaw
	car.body.pitch.rotation.x = -pitch
	if car.body.fittings:
		car.body.fittings.aim(car.body,recoil,hood_aim() if car.mounts.hood_mount else Vector3.BACK)
	else:
		car.sockets.roof_mount.position.z = -recoil.x*.07


func hood_aim() -> Vector3:
	var way := toward(mount("hood_mount")) if goal.is_finite() else Vector3.BACK
	return Vector3(clampf(way.x/maxf(way.z,.1),-.22,.22),clampf(way.y/maxf(way.z,.1),-.16,.2),1).normalized()


func seek() -> void:
	var line: Array = car.view.line()
	var eye: Vector3 = line[0]
	var way: Vector3 = line[1]
	var skip := [car.get_rid(),game.player.get_rid()]
	goal = game.ray(eye,eye+way*140,skip).get("position",eye+way*140)
	# Thumbs and a bouncing truck are coarse. Settle on a hostile close to the line that the gun can see.
	var best := INF
	# Keep the old sight cone when the camera clears the taller light rack.
	# Near the hood the optical and tracking centres coincide again.
	var offset: float = car.view.rack_clearance()*(1.-smoothstep(0,1,car.view.mix))
	var sight := eye-Vector3.UP*offset
	for body in game.targets:
		if not is_instance_valid(body) or not body.visible:
			continue
		var road: bool = body.has_meta("road")
		var chest: Vector3 = body.global_position+Vector3.UP*1.05 if road else Creatures.middle(body)
		var far := sight.distance_to(chest)
		# A car fills more of the view the closer it is, so the pull grows with it.
		var reach: float = (.105 if Front.touch else .06)+(1.6/maxf(far,6) if road else 0.0)
		var off: float = way.angle_to(sight.direction_to(chest))/reach
		if off<1 and off<best and mount("roof_mount").distance_to(chest)<(110.0 if road else 95.0) and game.ray(mount("roof_mount"),chest,skip).get("collider")==body:
			best = off
			goal = chest
			mark = body


func mount(slot: String) -> Vector3:
	return car.body.muzzle(car.body.pitch if slot=="roof_mount" else car.sockets[slot],0)


func fire(slot: String) -> bool:
	if not car.driving or car.hp<=0 or not car.cooldown.has(slot) or car.cooldown[slot]>0 or not car.mounts[slot] or jammed[slot]:
		return false
	var id: String = car.mounts[slot]
	var mod: Dictionary = car.mods[id]
	car.cooldown[slot] = int(mod.cooldown)
	heat[slot] = minf(1,heat[slot]+float(mod.heat))
	rest[slot] = PAUSE
	if heat[slot]>=1:
		jammed[slot] = true
		game.sounds.at("hot",mount(slot))
	held = 2
	var way := Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	if slot=="hood_mount":
		way = hood_aim()
	way = car.global_basis*way
	var base := mount(slot)
	if car.body.fittings:
		# The bore is 20 mm above the trunnion, exactly as the flare is.
		var socket: Node3D = car.sockets[slot]
		base += car.global_basis*(car.body.global_basis.inverse()*socket.global_basis.y)*.02
	var tip := base+way*1.24
	var end := tip+way*110
	var hit: Dictionary = game.ray(base,end,[car.get_rid(),game.player.get_rid()])
	var heavy: bool = id in ["rocket_pod","harpoon"]
	game.sounds.at("report",tip,1.0,.75 if heavy else 1.15)
	end = hit.get("position",end)
	fx[slot].fire(tip,end,false)
	var struck = hit.get("collider")
	var fixed: bool = struck is StaticBody3D or (struck!=null and struck.is_class("Terrain3D"))
	game.armory.vfx.shoot(tip,end,hit.get("normal",Vector3.UP),Feel.surface(struck),fixed,Color("ffc46a"),180)
	kick = 1
	recoil[0 if slot=="roof_mount" else 1] = 1
	car.apply_impulse(-way*(700.0 if heavy else 60.0),base-car.global_position)
	car.view.jolt(.32 if heavy else .12)
	if hit and game.targets.has(struck):
		game.hurt(struck,int(mod.damage)+game.progress.bonus("vehicle_damage"))
		game.hit = 9
		game.audio.cue("combat.hit_confirm")
	if hit and id=="rocket_pod":
		Blast.at(game,hit.position,4,40,false,struck)
	return true
