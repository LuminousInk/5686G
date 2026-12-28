extends RefCounted

# Driving combat: boost, heat, bombs, rams, chases, a whole fight, wreck and tow, a timed course, and a minute on I-35 without anybody stuck.
const FAST := 8


# Run the same sixtieth-of-a-second ticks at eight times real speed.
static func hurry(on: bool) -> void:
	Engine.physics_ticks_per_second = 60*FAST if on else 60
	Engine.time_scale = float(FAST) if on else 1.0


static func ticks(game, count: int) -> void:
	for i in count:
		await game.get_tree().physics_frame


# Put the truck on I-35, pointing along it, at rest.
static func stage(game, north: float) -> void:
	var car = game.car
	var world = game.corridor
	if not car.driving:
		game.player.position = car.position+Vector3(1.6,.003,0)
		car.enter_vehicle()
	car.hp = car.max_hull()
	var at: Vector3 = world.position+world.roads[0].at_north(north)
	var on: Vector3 = world.position+world.roads[0].at_north(north+20)
	car.global_transform = Transform3D(Basis(Vector3.UP,atan2(on.x-at.x,on.z-at.z)),at+Vector3.UP*.6)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.settle()
	car.drive(Vector2.ZERO)
	car.boost.reset()
	car.boost.meter = 1.0
	world.refresh(car.position)
	await ticks(game,30)


# Keep to the road the way a driver would: ease off for bends, back out of a bank.
static func follow(game, pedal: float) -> void:
	var car = game.car
	var world = game.corridor
	var north: float = world.position.z-car.position.z
	var pace: float = car.pace()
	var to: Vector3 = car.to_local(world.position+world.roads[0].at_north(north+maxf(14,pace*.9)))
	var far: Vector3 = car.to_local(world.position+world.roads[0].at_north(north+maxf(30,pace*2.2)))
	var bend := absf(atan2(far.x,far.z))
	if pace>lerpf(45,14,clampf(bend/.7,0,1)):
		pedal = -.7
	var wedged: int = car.get_meta("wedged",0)
	wedged = wedged-1 if wedged<0 else wedged+1 if absf(pace)<1.5 and pedal>0 else 0
	if wedged>45:
		wedged = -1
	elif wedged<-60:
		wedged = 0
	car.set_meta("wedged",wedged)
	var steer := clampf(atan2(to.x,to.z)*2.2,-1,1)
	car.drive(Vector2(-steer if wedged<0 else steer,-1.0 if wedged<0 else pedal))


static func run(game, check: Callable) -> void:
	hurry(true)
	var car = game.car
	game.hp = game.progress.max_hp()
	await boosting(game,check)
	await weapons(game,check)
	await ramming(game,check)
	await chase(game,check)
	await minute(game,check)
	await beasts(game,check)
	await course(game,check)
	await wreck(game,check)
	hurry(false)
	car.drive(Vector2.ZERO)


static func boosting(game, check: Callable) -> void:
	var car = game.car
	await stage(game,6000)
	for i in 90:
		follow(game,1)
		await ticks(game,1)
	var plain: float = car.pace()
	await stage(game,6000)
	car.boost.held = true
	for i in 90:
		follow(game,1)
		await ticks(game,1)
	var quick: float = car.pace()
	var spent: float = car.boost.meter
	for i in 120:
		follow(game,1)
		await ticks(game,1)
	var dry: bool = not car.boost.on and car.boost.meter<TruckBoost.START+.1
	car.boost.held = false
	for i in 330:
		follow(game,.4)
		await ticks(game,1)
	check.call(quick>plain+9 and spent<.55 and dry and car.boost.meter==1,"boost shoves at once, runs dry and refills (%.0f against %.0f m/s)" % [quick,plain])


static func weapons(game, check: Callable) -> void:
	var car = game.car
	await stage(game,6000)
	var ammo: int = game.bag.count("ammo")
	car.mounts.roof_mount = car.STARTER
	car.guns.reset()
	var shots := 0
	for i in 600:
		shots += int(car.fire_vehicle_weapon("roof_mount"))
		await ticks(game,1)
		if car.guns.jammed.roof_mount:
			break
	var hot: bool = car.guns.jammed.roof_mount and not car.fire_vehicle_weapon("roof_mount")
	await ticks(game,130)
	var cool: bool = car.fire_vehicle_weapon("roof_mount")
	check.call(shots>20 and hot and cool and game.bag.count("ammo")==ammo,"the roof gun overheats and cools, and never spends rifle ammo (%d rounds)" % shots)
	var foe = game.spawn_enemy("raider",car.position+car.global_basis.z*24)
	foe.position.y = car.position.y
	var other = game.spawn_enemy("raider",foe.position+car.global_basis.x*3)
	await ticks(game,20)
	var thrown: bool = car.lob.throw() and not car.lob.throw()
	await ticks(game,160)
	check.call(thrown and not game.targets.has(foe) and not game.targets.has(other) and car.lob.throw(),"a barrel bomb clears a group and comes back by itself")
	# The dead lie across the lane. They must not hold a truck.
	var mark: Vector3 = car.position
	var lane: Vector3 = foe.position
	for i in 270:
		var to: Vector3 = car.to_local(lane)
		car.drive(Vector2(clampf(atan2(to.x,to.z)*2.2,-1,1) if to.z>4 else 0.0,1))
		await ticks(game,1)
	check.call(car.position.distance_to(mark)>34,"bodies on the road do not stop the truck (%.0f m)" % car.position.distance_to(mark))


static func ramming(game, check: Callable) -> void:
	var car = game.car
	await stage(game,6000)
	var fight := RoadFight.begin(game,[{"kind":"buggy"}],car.position+car.global_basis.z*42)
	var foe: RoadCar = fight.cars[0]
	# Parked across the road, so only the truck brings any speed.
	foe.set_physics_process(false)
	var hull: int = car.hp
	car.boost.held = true
	for i in 200:
		var to: Vector3 = car.to_local(foe.position)
		car.drive(Vector2(clampf(atan2(to.x,to.z)*2.2,-1,1),1))
		if to.length()<6:
			foe.set_physics_process(true)
		await ticks(game,1)
		if foe.dead:
			break
	car.boost.held = false
	check.call(foe.dead and not fight.live and car.hp>hull-25 and car.pace()>12,"a boosted ram kills a buggy and drives on (hull %d of %d, %.0f m/s, foe %d)" % [car.hp,hull,car.pace(),foe.get_meta("hp")])
	fight.end()
	await ticks(game,2)


static func chase(game, check: Callable) -> void:
	var car = game.car
	await stage(game,6000)
	var seen := [0,0]
	var fight := RoadFight.begin(game,[{"kind":"buggy"},{"kind":"gunner"}],car.position-car.global_basis.z*70)
	fight.wrecked.connect(func(count): seen[0] += 1; seen[1] = count)
	var clear := [false]
	fight.cleared.connect(func(): clear[0] = true)
	var foe: RoadCar = fight.cars[0]
	var gap := foe.position.distance_to(car.position)
	var near := INF
	for i in 720:
		follow(game,.8)
		await ticks(game,1)
		near = minf(near,foe.position.distance_to(car.position))
	var caps: int = game.bag.count("caps")
	var xp: int = game.progress.xp
	check.call(gap>60 and near<9 and car.hp<car.max_hull(),"a buggy runs the truck down from 70 m and hurts it (closest %.1f m)" % near)
	game.hurt(foe,60)
	var wounded: bool = int(foe.get_meta("hp"))>0 and foe.health()<1
	game.hurt(foe,2000)
	var one: bool = foe.dead and foe.collision_layer==0 and not game.targets.has(foe) and seen==[1,1] and not clear[0]
	game.hurt(fight.cars[0],2000)
	check.call(wounded and one and seen==[2,0] and clear[0] and game.bag.count("caps")==caps+15 and game.progress.xp>xp,"rifle damage wrecks cars, wrecks pay, and the fight clears")
	await ticks(game,int(RoadWreck.BURNT*60)+100)
	check.call(not is_instance_valid(fight) and not is_instance_valid(foe),"hulks burn out and leave nothing behind")


# Sixty seconds down I-35 with every kind on the truck's tail.
static func minute(game, check: Callable) -> void:
	var car = game.car
	await stage(game,6200)
	var fight := RoadFight.begin(game,[{"kind":"buggy"},{"kind":"buggy"},{"kind":"gunner"},{"kind":"rammer"}],car.position-car.global_basis.z*35)
	var good := true
	var longest := {}
	var idle := {}
	var modes := {}
	for i in 3600:
		car.hp = car.max_hull()
		follow(game,.85)
		car.boost.held = i%700>640
		await ticks(game,1)
		for foe: RoadCar in fight.cars:
			good = good and foe.position.is_finite() and foe.vel.is_finite() and is_finite(foe.yaw) and absf(foe.position.y-fight.ground(foe.position))<9
			idle[foe] = idle.get(foe,0)+1 if absf(foe.pace())<1.5 else 0
			longest[foe] = maxi(longest.get(foe,0),idle[foe])
			modes[foe.mind.mode] = true
	good = good and car.position.is_finite() and car.linear_velocity.is_finite() and car.pace()>10
	var worst: int = longest.values().max()
	var close := 0
	for foe: RoadCar in fight.cars:
		close += int(foe.position.distance_to(car.position)<90)
		# Scraping the scenery may kill one. It must never hold one.
		good = good and longest[foe]<240
	var left := fight.cars.size()
	check.call(good and left>=2 and close>=left-1 and modes.has("flank") and modes.has("ram") and modes.has("break"),"a minute of pursuit on I-35: %d of 4 still at it, %d close, longest halt %.1f s, truck at %.0f m/s" % [left,close,worst/60.0,car.pace()])
	car.boost.held = false
	fight.end()
	await ticks(game,3)
	check.call(not game.targets.any(func(body): return not is_instance_valid(body) or body.has_meta("road")),"ending a fight takes its cars off the list")


static func beasts(game, check: Callable) -> void:
	var car = game.car
	await stage(game,6000)
	car.hp = car.max_hull()
	var fight := RoadFight.begin(game,[{"kind":"marauder"}],car.position-car.global_basis.z*25)
	var beast: RoadBeast = fight.beasts[0]
	var rode := false
	var shaken := false
	for i in 1500:
		follow(game,.7)
		car.boost.held = rode
		await ticks(game,1)
		rode = rode or beast.ride>0
		if rode and beast.ride<=0:
			shaken = true
			break
	car.boost.held = false
	check.call(rode and shaken and car.hp<car.max_hull(),"a marauder leaps onto the truck and boost shakes it off")
	# Left far behind on rough ground, it must find its way back.
	beast.body.position -= car.global_basis.z*260
	for i in 420:
		follow(game,.8)
		await ticks(game,1)
	check.call(beast.body.position.distance_to(car.position)<60,"an outrun beast rejoins the chase (%.0f m)" % beast.body.position.distance_to(car.position))
	game.hurt(beast.body,5000)
	await ticks(game,3)
	check.call(not fight.live,"killing the last beast clears the fight")


static func course(game, check: Callable) -> void:
	var car = game.car
	var world = game.corridor
	await stage(game,6000)
	var points := []
	for i in 5:
		points.append(world.position+world.roads[0].at_north(6040+i*60))
	var seen := []
	var result := [-1.0,false]
	var loop := RoadRun.begin(game,points,40)
	loop.passed.connect(func(i): seen.append(i))
	loop.done.connect(func(time): result[0] = time)
	for i in 2000:
		follow(game,1)
		await ticks(game,1)
		if result[0]>=0:
			break
	loop = RoadRun.begin(game,[car.position,car.position+Vector3(900,0,0)],1.0)
	loop.failed.connect(func(): result[1] = true)
	await ticks(game,120)
	check.call(seen==[0,1,2,3,4] and result[0]>4 and result[0]<30 and result[1],"a course of five gates is run in %.1f s, and a late one fails" % result[0])


static func wreck(game, check: Callable) -> void:
	var car = game.car
	await stage(game,6000)
	game.hp = 30
	var lost := [false]
	var fight := RoadFight.begin(game,[{"kind":"buggy"}],car.position-car.global_basis.z*300)
	fight.lost.connect(func(): lost[0] = true)
	fight.cars[0].set_physics_process(false)
	car.drive(Vector2(0,1))
	game.damage(9999)
	await ticks(game,60)
	var burning: bool = car.driving and car.wreck.burn>0
	await ticks(game,90)
	check.call(burning and not car.driving and car.hp==0 and game.hp>=5 and game.hp<30 and game.player.visible,"a dead truck burns, then throws the driver clear alive")
	var offered: bool = car.wreck.offer() and car.wreck.call_tow()
	await ticks(game,200)
	check.call(offered and lost[0] and car.position.distance_to(car.HOME)<6 and game.player.position.distance_to(car.position)<6 and car.hp==car.max_hull()/2 and car.enter_vehicle(),"a tow brings truck and driver home, drivable, and ends the fight")
	car.leave(car.position+Vector3(1.8,.05,0))
	game.hp = game.progress.max_hp()
	await ticks(game,10)
