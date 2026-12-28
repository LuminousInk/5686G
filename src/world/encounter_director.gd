extends Node

const Cast = preload("res://world/population/cast.gd")
const MARCHERS := {
	"ranger":["ranger","patrolmen-1"],"cleric":["carthage-1","witch"],
	"sister":["warden","rose-1"],"merchant":["porter-pecos-2","los-2"],
	"bos_recon":["patrol","tex_bos-1"]}

# Lane index, north interval (metres), formation, speed in m/s.
const RUNS := {
	"Comanches":[1,2260,5200,["buggy","buggy","buggy"],15.0],
	"Ordo Machina":[7,440,2360,["cleric","cleric"],2.3],
	"Ashen Rose":[0,30,3000,["sister","sister"],2.1],
	"Half-Life Syndicate":[5,11000,13200,["merchant","merchant"],1.6],
	"Texas Rangers":[0,4200,7200,["ranger","ranger"],3.2],
	"Wattz":[1,3500,5250,["securitron","protectron","securitron","eyebot"],3.6],
	"Brotherhood":[0,9340,11300,["bos_recon","bos_recon"],2.4],
	"Comanche outriders":[0,7700,10800,["buggy","buggy"],14.0]}
const CODES := {
	"buggy":"423B347222","ranger":"F0D00B198C","cleric":"24D93567C6",
	"sister":"24D93567C6","merchant":"24D93567C6","bos_recon":"FA3265F9F9",
	"securitron":"8C1B5B8FE6","protectron":"627DD7EC5B","eyebot":"45C8B581F8"}
const NESTS := {"belton":"feral_ghoul","mart":"feral_ghoul","cavern":"feral_ghoul",
	"poseidon":"tar_ghoul","river_walk":"feral_ghoul","gruene":"feral_ghoul","nukees":"feral_ghoul",
	"paluxy":"deathclaw","comanche_peak":"glowing_one","dealey":"glowing_one"}
var world
var game
var routes := {}
var threats := {}
var elapsed := 0.0
var next_check := 0.0
var seed_used := -1


func setup(corridor) -> void:
	world = corridor
	game = world.game
	reset()


func reset() -> void:
	retire_truck()
	for state in routes.values():
		for member in state.members:
			member.queue_free()
	for id in threats.keys():
		retire(id)
	routes.clear()
	elapsed = 0
	next_check = 0
	seed_used = game.progress.corridor_seed
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_used
	for id in RUNS:
		var row: Array = RUNS[id]
		var road = world.roads[row[0]]
		var a: float = road.curve.get_closest_offset(road.at_north(row[1])*Vector3(1,0,1))
		var b: float = road.curve.get_closest_offset(road.at_north(row[2])*Vector3(1,0,1))
		routes[id] = {"start":minf(a,b),"span":maxf(1,absf(a-b)),"phase":rng.randf()*absf(a-b),"members":[]}


func member(role: String, group: String, index: int) -> Node3D:
	if MARCHERS.has(role):
		var pivot := Node3D.new()
		var kit: String = MARCHERS[role][index%MARCHERS[role].size()]
		var walker := Cast.person(pivot,kit,group.hash()+index*13,true,"case")
		if walker:
			walker.rotate_y(PI)
			pivot.set_meta("patrol",group)
			add_child(pivot)
			return pivot
		pivot.free()
	var vehicle := role=="buggy"
	var key := "vehicle.comanche_buggy" if vehicle else ("npc.securitron_wattz" if role=="securitron" else "npc."+role)
	var code: String = "LS-"+CODES[role]
	var size: Array = world.resolver.references[code].size
	var box := Vector3(size[0],size[1],size[2]) if size else Vector3(.75,1.8,.7)
	var spec: Dictionary = world.resolver.spec(key,box,Color("964d30" if vehicle else "ba945a"),group)
	spec.ls_tag = code
	spec.collision = "none"
	var part: Node3D = world.resolver.create(spec)
	add_child(part)
	return part


func patrol(id: String, observer: Vector3) -> void:
	var state: Dictionary = routes[id]
	var row: Array = RUNS[id]
	var road = world.roads[row[0]]
	var along := float(state.phase)+elapsed*float(row[4])
	var offset: float = state.start+pingpong(along,state.span)
	var heading := 1.0 if fmod(along,state.span*2)<state.span else -1.0
	var center: Vector3 = road.curve.sample_baked(offset)+world.position
	if Vector2(observer.x-center.x,observer.z-center.z).length()>350:
		for unit in state.members:
			unit.queue_free()
		state.members.clear()
		return
	if state.members.size()<row[3].size():
		state.members.append(member(row[3][state.members.size()],id,state.members.size()))
	for i in state.members.size():
		var dist := clampf(offset-i*7*heading,1,road.curve.get_baked_length()-1)
		var point: Vector3 = road.curve.sample_baked(dist)
		var forward := point.direction_to(road.curve.sample_baked(dist+heading))
		var lane: float = 2.5 if row[3][i]=="buggy" else road.half-.48
		point += forward.cross(Vector3.UP)*lane
		state.members[i].position = road.drape(point)+world.position+Vector3.UP*.04
		if row[3][i]=="eyebot":
			state.members[i].position.y += 1.4+sin(elapsed)*.12
		state.members[i].basis = Basis.looking_at(forward)


func retire(id: String) -> void:
	for enemy in threats[id]:
		if is_instance_valid(enemy):
			game.targets.erase(enemy)
			enemy.queue_free()
	threats.erase(id)


func nest(id: String, at: Vector3) -> void:
	var anchor: Vector3 = world.sectors.location(id,[0,0,0])
	var dist := anchor.distance_to(at)
	if threats.has(id):
		if dist>360:
			retire(id)
		return
	if dist>105 or not world.sectors.loaded.has(id):
		return
	if id=="river_walk" and world.south.secured():
		return
	var kind: String = NESTS[id]
	var apex := kind=="deathclaw"
	if apex and game.saves.deltas.sectors.get(id,{}).has("paluxy_apex"):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_used+id.hash()
	threats[id] = []
	for i in (1 if apex else 2):
		var pos: Vector3 = world.sectors.location(id,[rng.randf_range(-6,6),.3,-6-i*4])
		if id=="poseidon":
			pos = world.sectors.location(id,[-26-i*6,.35,9])
		if id=="river_walk":
			if world.south.defeated(i):
				continue
			pos = world.sectors.location(id,[world.south.EAST,.55,6-11*i])
		var spec: Dictionary = world.resolver.spec("npc."+kind,Vector3(1.5,2.8,1.9) if apex else Vector3(.68,1.8,.5),
			Color("7f4731" if apex else ("90b252" if kind=="glowing_one" else ("28221d" if kind=="tar_ghoul" else "816453"))),kind)
		if apex:
			spec.ls_tag = "LS-CE7566734D"
			spec.instance_id = "paluxy_apex"
		var actor: CharacterBody3D = game.spawn_enemy("ghoul_hardened" if apex else "ghoul",pos,"",spec)
		if id=="river_walk":
			actor.set_meta("instance_id","boat_ghoul_"+str(i))
			actor.set_meta("unique_sector",id)
		if apex:
			actor.set_meta("hp",260)
			actor.set_meta("unique_sector",id)
		threats[id].append(actor)


func update(at: Vector3, dt: float) -> void:
	if seed_used!=game.progress.corridor_seed:
		reset()
	elapsed += dt
	pursuit(at,dt)
	for id in RUNS:
		patrol(id,at)
	if elapsed>=next_check:
		next_check = elapsed+.5
		for id in NESTS:
			nest(id,at)
	for id in threats:
		for enemy in threats[id]:
			if not is_instance_valid(enemy) or not game.targets.has(enemy):
				continue
			var delta: Vector3 = at-enemy.position
			var brain = enemy.get_node("Brain")
			if game.car.driving and delta.length()<3.4:
				if brain.cooldown<=0:
					game.car.hp = maxi(0,game.car.hp-(25 if id=="paluxy" else 4))
					brain.cooldown = 65
				brain.cooldown -= 1
				continue
			if not brain.act():
				var speed := 6.5 if id=="paluxy" else 3.8
				enemy.velocity = (delta*Vector3(1,0,1)).normalized()*speed
				enemy.velocity.y = -3
				enemy.move_and_slide()


var truck: CharacterBody3D
var phase := "waypoint"
var phase_time := 0.0
var shot_delay := 0.0
var next_spawn := 0.0
var intercept := Vector3.ZERO


func retire_truck():
	if is_instance_valid(truck):
		game.targets.erase(truck)
		truck.queue_free()
	truck = null
	next_spawn = 0


func transition(mode: String):
	phase = mode
	phase_time = 0


func pursuit(at: Vector3, dt: float):
	var road = world.roads[0]
	var curve: Curve3D = road.curve
	var local: Vector3 = at-world.position
	var offset := curve.get_closest_offset(local)
	if not is_instance_valid(truck):
		if not game.car.driving or elapsed<next_spawn or absf(local.z)<850:
			return
		var near := curve.sample_baked(offset)
		if Vector2(near.x-local.x,near.z-local.z).length()>32:
			return
		var ahead := offset+65 if offset+65<curve.get_baked_length() else offset-65
		var spawn: Vector3 = road.drape(curve.sample_baked(ahead))+world.position
		var spec: Dictionary = world.resolver.spec("vehicle.comanche_buggy",Vector3(2,1.9,5.2),Color("944134"),"Mutant Technical")
		truck = game.spawn_enemy("raider_veteran",spawn,"",spec)
		truck.set_meta("hp",185)
		var shape := BoxShape3D.new()
		shape.size = Vector3(2,1.85,4.7)
		truck.get_child(0).shape = shape
		transition("waypoint")
		shot_delay = 2
	if not game.targets.has(truck):
		next_spawn = elapsed+100
		return
	var distance := truck.position.distance_to(at)
	if distance>180:
		retire_truck()
		next_spawn = elapsed+30
		return
	var muzzle := truck.position+Vector3.UP*2.2
	var aim := at+Vector3.UP
	var hit: Dictionary = game.ray(muzzle,aim,[truck.get_rid()])
	var clear: bool = hit.is_empty() or hit.collider==game.car or hit.collider==game.player
	phase_time += dt
	shot_delay -= dt
	var goal := at
	var speed := 29.0
	if phase=="waypoint":
		goal = road.drape(curve.sample_baked(offset))+world.position
		speed = 14
		if clear and distance<72:
			transition("pursuit")
	elif phase=="pursuit":
		if not clear:
			transition("waypoint")
		elif distance<18:
			transition("orbit")
	elif phase=="orbit":
		var radial := (truck.position-at)*Vector3(1,0,1)
		goal = at+radial.normalized().rotated(Vector3.UP,.66)*15
		speed = 13
		if distance>32:
			transition("pursuit")
		elif phase_time>3 and clear and game.car.driving:
			intercept = at+game.car.linear_velocity*.36
			transition("ram")
	else:
		goal = intercept
		speed = 35
		if distance<4.6 or phase_time>1.1:
			if distance<4.6 and game.car.driving:
				game.damage(23)
			transition("orbit")
	if clear and distance<46 and shot_delay<=0:
		game.armory.vfx.shoot(muzzle,aim,Vector3.UP,"metal",false,Color("ffc579"),155)
		game.damage(5)
		shot_delay = 1.6
	var step := (goal-truck.position)*Vector3(1,0,1)
	if step.length()>.2:
		truck.basis = Basis.looking_at(step)
		truck.position = road.drape(truck.position-world.position+step.limit_length(speed*dt))+world.position
