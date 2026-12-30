extends TruckChassis

# The player's truck: who is in it, what it carries, what breaks it. The driving itself is in TruckChassis.
const HOME := Vector3(22.5,0,18.5)
# Nose to the open yard, so the first press of the gas goes somewhere.
const HOME_YAW := -1.25
const REPAIR := {"metal_scrap":2,"rubber":1}
const EXIT_SPEED := 3.0
signal towed
signal restored
var game
var bay
var driving := false
var hp := 160
var trunk := InventoryState.new()
var mods: Dictionary
# A light machine gun is bolted on from the first day. The bay sells better.
const STARTER := "yard_mg"
var mounts := {"roof_mount":STARTER,"hood_mount":"","bumper_mount":"","chassis_armor":""}
var sockets := {}
var cooldown := {"roof_mount":0,"hood_mount":0}
var impact_wait := 0
var landed := 0
var seat := Transform3D.IDENTITY
var parting := 0
var body := TruckLook.new()
var view: TruckView
var guns: TruckGuns
var ram: TruckRam
var space: TruckSpace
var siege: TruckSiege
var boost: TruckBoost
var lob: TruckLob
var wreck: TruckWreck
var sound := TruckSound.new()
var trail := TruckTrail.new()
var owner_variant_marker: Dictionary={}
var allow_legacy_variant_load:=false
var variant_start_failed:=false


func _ready() -> void:
	game = get_parent()
	mods = game.data("vehicles/vehicle_mods").mods
	trunk.catalog = game.bag.catalog
	position = HOME
	rotation.y = HOME_YAW
	var choice: Dictionary=preload("res://vehicles/owner_fleet_choice.gd").consume()
	if not choice.is_empty():
		if build_measured(choice.config,choice.id,choice.fit):
			owner_variant_marker=choice.marker
			allow_legacy_variant_load=choice.initial_legacy
		else:
			# Existing Continue preflight must deny; never silently use this
			# temporary stock body to interpret a marked/selected checkpoint.
			variant_start_failed=true
			build(game.data("vehicles/truck"))
	else:
		build(game.data("vehicles/truck"))
	body.setup(self)
	view = TruckView.new(self)
	guns = TruckGuns.new(self)
	ram = TruckRam.new(self)
	space = TruckSpace.new(self)
	siege = TruckSiege.new(self)
	boost = TruckBoost.new(self)
	lob = TruckLob.new(self)
	wreck = TruckWreck.new(self)
	sound.setup(self)
	trail.setup(self)
	sockets.roof_mount = Visuals.pivot(body.pitch,"RoofMount")
	sockets.hood_mount = body.marks.HoodMount
	sockets.bumper_mount = body.marks.BumperMount
	sockets.chassis_armor = body.marks.Armor if not measured_fit.is_empty() else Visuals.pivot(body,"Armor",Vector3(0,.86,.05))
	guns.fit()
	crashed.connect(impact)
	stranded.connect(unstick)
	bay = preload("res://vehicles/vehicle_bay.gd").new(self)
	bay.refresh()


func max_hull() -> int:
	return 160+game.progress.bonus("hull")+(80 if mounts.chassis_armor else 0)


func enter_vehicle() -> bool:
	if driving or game.hp<=0 or game.modal or (not space.board_near() if not measured_fit.is_empty() else game.player.position.distance_to(position)>4.6):
		return false
	if game.watch!=null and (not game.convoy.active() or not "truck" in game.convoy.fixed):
		game.notify("The convoy truck needs repair first.")
		return false
	# A load still setting the truck down must not pull it back from under its driver.
	landed = 0
	driving = true
	running = true
	settle()
	game.player.set_physics_process(false)
	game.player.collision_layer = 0
	# The hidden driver rides at the origin and must not count as a knock.
	add_collision_exception_with(game.player)
	parting = 0
	game.player.hide()
	game.yard.select(-1)
	game.conversation.camera.make_current()
	view.start()
	if hp==0:
		game.notify("Hull wrecked   ·   Repair to drive")
	return true


func exit_vehicle() -> bool:
	if not driving:
		return false
	if linear_velocity.length()>EXIT_SPEED:
		game.notify("Too fast   ·   Slow down to get out")
		return false
	var spot := space.step_out()
	if not spot.is_finite():
		game.notify("Both doors blocked   ·   Move the truck")
		return false
	leave(spot)
	return true


func leave(at: Vector3) -> void:
	driving = false
	running = false
	boost.reset()
	drive(Vector2.ZERO)
	view.stop()
	game.player.position = at
	game.player.velocity = Vector3.ZERO
	game.player.collision_layer = 1
	# The driver is swept from the seat to the ground next tick, and would shove the truck on the way.
	parting = 4
	game.player.show()
	game.player.set_physics_process(true)
	game.player.rotation.y = rotation.y+PI
	game.player.camera.make_current()


func toggle_camera() -> void:
	if driving:
		if not measured_fit.is_empty() and measured_fit.camera.hood==null:
			game.notify("Chase view only for this owner vehicle.")
			return
		view.hood = not view.hood
		view.gaze = Vector2.ZERO


func look(radians: Vector2) -> void:
	view.look(radians)


func velocity_at(point: Vector3) -> Vector3:
	return linear_velocity+angular_velocity.cross(point-global_transform*center_of_mass)


func roughness() -> float:
	if measured_fit.is_empty():
		return spec.surfaces[wheels[2].surface].loose
	var total:=0.0
	for wheel in wheels:
		total+=float(spec.surfaces[wheel.surface].loose)
	return total/maxi(1,wheels.size())


func gear_text() -> String:
	return "R" if engine.gear<0 else "N" if absf(pace())<.3 and is_zero_approx(axis.y) else str(engine.gear)


func _physics_process(delta: float) -> void:
	for slot in cooldown:
		cooldown[slot] = maxi(0,cooldown[slot]-1)
	impact_wait = maxi(0,impact_wait-1)
	if landed>0:
		# A pose set between ticks can be undone by the last step of a rolling body. Set it again here.
		if landed==3:
			transform = seat
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO
			settle()
		landed -= 1
		if landed==0:
			touch_down()
	if parting>0:
		parting -= 1
		if parting==0:
			remove_collision_exception_with(game.player)
	running = driving and hp>0 and game.hp>0
	boost.tick(delta)
	super(delta)
	ram.tick(delta)
	siege.tick()
	lob.tick(delta)
	wreck.tick(delta)
	body.advance()
	guns.tick(delta)
	if landing>1.6:
		view.jolt(clampf(landing*.12,.15,.8))
		sound.thump(clampf(landing*.2,.2,1.2))
	for wheel in wheels:
		if wheel.grounded and wheel.speed_up>2.1:
			sound.thump(clampf(wheel.speed_up*.1,.15,.7))
			view.jolt(clampf(wheel.speed_up*.035,0,.3))
	if driving:
		game.player.position = position
		if game.hp<=0:
			leave(position+Vector3.UP*2.1)


func _process(delta: float) -> void:
	body.tick(delta)
	sound.tick(delta)
	trail.tick()
	boost.draw()
	wreck.draw()
	if driving:
		view.tick(delta)


# Harder knocks cost far more than soft ones. The nose is strong, the flanks are not.
func impact(severity: float, way: Vector3, _struck: Node) -> void:
	bumped(severity)
	if impact_wait>0 or severity<2.4:
		return
	var from := (global_basis.inverse()*way).z
	var cost := pow(severity-2,1.25)*1.6
	if from<-.6:
		cost *= .4 if mounts.bumper_mount else .85
	elif from<.6:
		cost *= 1.2
	if boost.on:
		cost *= .5
	if mounts.chassis_armor:
		cost *= .7
	hp = maxi(0,hp-maxi(1,roundi(cost)))
	impact_wait = 18


# A blow from an enemy vehicle. A boosting truck shrugs most of it off.
func rammed(severity: float, amount: float) -> void:
	bumped(severity)
	var share := (.4 if boost.on else 1.0)*(.7 if mounts.chassis_armor else 1.0)
	hp = maxi(0,hp-roundi(amount*share))


# Scrap torn off a wreck patches the hull on the move.
func patch(amount: int) -> void:
	if hp>0:
		hp = mini(max_hull(),hp+amount)


# A wreck stops nothing: the blow goes through to the driver.
func wound(amount: int) -> void:
	if not game.invincible:
		game.hp = maxi(0,game.hp-maxi(0,amount-game.progress.bonus("resist")))


func bumped(severity: float) -> void:
	view.jolt(clampf(severity*.07,.1,1))
	if severity>2:
		sound.crash(clampf(severity*.09,.15,1.3))
	else:
		sound.thump(.4)


func repair() -> bool:
	if hp>=max_hull() or game.player.position.distance_to(position)>4.6 or not game.bag.exchange(InventoryState.payment(REPAIR)):
		return false
	hp = mini(max_hull(),hp+45)
	return true


func install_vehicle_mod(slot: String, id: String) -> bool:
	if not bay.near() or not mounts.has(slot) or mounts[slot]==id:
		return false
	if id and (not mods.has(id) or mods[id].slot!=slot or not game.bag.exchange(InventoryState.payment(mods[id].cost))):
		return false
	var before := max_hull()
	mounts[slot] = id if id or slot!="roof_mount" else STARTER
	hp = clampi(hp+maxi(0,max_hull()-before),0,max_hull())
	bay.refresh()
	return true


func fire_vehicle_weapon(slot: String) -> bool:
	return guns.fire(slot)


# Loaded pose, two ticks later when the yard is rebuilt around it. Move only if something is in the way.
func touch_down() -> void:
	var under: Dictionary = game.ray(position+Vector3.UP*2,position-Vector3.UP*6,space.others())
	if under.is_empty():
		# The far ground is not streamed yet. Hold still until someone comes for the truck.
		freeze = true
		return
	if not space.open(global_transform) or global_basis.y.y<.4:
		unstick()


func unstick() -> void:
	var pose = space.clear(Vector3(position.x,position.y,position.z),rotation.y)
	if pose==null:
		if not measured_fit.is_empty():
			freeze=true
			game.notify("No clear ground for the selected owner vehicle.")
			return
		pose = Transform3D(Basis(Vector3.UP,HOME_YAW),HOME)
	global_transform = pose
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	settle()
	body.snap()
	game.notify("Truck moved to clear ground")
