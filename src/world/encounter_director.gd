extends Node

# Lane index, north interval (metres), formation, speed in m/s.
const RUNS := {
	"Comanches":[1,2260,5200,["buggy","buggy","buggy"],15.0],
	"Ordo Machina":[7,440,2360,["cleric","cleric"],2.3],
	"Ashen Rose":[0,30,3000,["sister","sister"],2.1],
	"Half-Life Syndicate":[5,11000,13200,["merchant","merchant"],1.6],
	"Texas Rangers":[0,4200,7200,["ranger","ranger"],3.2],
	"Wattz":[1,3500,5250,["securitron","protectron","securitron","assaultron"],3.6],
	"Brotherhood":[0,9340,11300,["bos_recon","bos_recon"],2.4],
	"Comanche outriders":[0,7700,10800,["buggy","buggy"],14.0]}
const CODES := {
	"buggy":"423B347222","ranger":"F0D00B198C","cleric":"24D93567C6",
	"sister":"24D93567C6","merchant":"24D93567C6","bos_recon":"FA3265F9F9",
	"securitron":"8C1B5B8FE6","protectron":"627DD7EC5B","assaultron":"98AF952AAA"}
const NESTS := {"belton":"feral_ghoul","mart":"feral_ghoul","cavern":"feral_ghoul",
	"river_walk":"feral_ghoul","gruene":"feral_ghoul","nukees":"feral_ghoul",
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


func member(role: String, group: String) -> Node3D:
	var vehicle := role=="buggy"
	var key := "vehicle.comanche_buggy" if vehicle else "npc."+role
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
		state.members.append(member(row[3][state.members.size()],id))
	for i in state.members.size():
		var dist := clampf(offset-i*7*heading,1,road.curve.get_baked_length()-1)
		var point: Vector3 = road.curve.sample_baked(dist)
		var forward := point.direction_to(road.curve.sample_baked(dist+heading))
		point += forward.cross(Vector3.UP)*2.5
		state.members[i].position = road.drape(point)+world.position+Vector3.UP*.04
		state.members[i].basis = Basis.looking_at(forward)


func retire(id: String) -> void:
	for enemy in threats[id]:
		if is_instance_valid(enemy):
			game.targets.erase(enemy)
			enemy.queue_free()
	threats.erase(id)


func member_key(id: String, index: int) -> String:
	return "paluxy_apex" if NESTS.get(id)=="deathclaw" else "nest_member_%d" % index


func valid_killed_member(sector: String, key: String) -> bool:
	if not NESTS.has(sector):
		return false
	for i in (1 if NESTS[sector]=="deathclaw" else 2):
		if key==member_key(sector,i):
			return true
	return false


func nest(id: String, at: Vector3) -> void:
	var anchor: Vector3 = world.sectors.location(id,[0,0,0])
	var dist := anchor.distance_to(at)
	if threats.has(id):
		if dist>360:
			retire(id)
		return
	if dist>105 or not world.sectors.loaded.has(id):
		return
	var mart_floor: Marker3D
	if id=="mart":
		# The Garden mart is raised above terrain. Wait until room and aisle
		# publication is complete before placing the existing feral group.
		if world.sectors.building.has(id):
			return
		mart_floor = world.sectors.loaded[id].get_node_or_null("Room_mart_mart_shell_02/PermanentShell/FloorCenter") as Marker3D
		if mart_floor==null:
			return
	var kind: String = NESTS[id]
	var apex := kind=="deathclaw"
	if apex and game.saves.deltas.sectors.get(id,{}).get("paluxy_apex",{}).get("kind")=="killed":
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_used+id.hash()
	threats[id] = []
	for i in (1 if apex else 2):
		var offset := rng.randf_range(-6,6)
		# Keep the Belton second slot clear of the existing spillway face.
		var z := -8.5 if id=="belton" and i==1 else float(-6-i*4)
		var pos: Vector3 = world.sectors.location(id,[offset,.3,z])
		if mart_floor!=null:
			pos = mart_floor.to_global(Vector3(offset*.3,.3,-6-i*4))
		var key := member_key(id,i)
		if game.saves.deltas.sectors.get(id,{}).get(key,{}).get("kind")=="killed":
			continue
		var spec: Dictionary = world.resolver.spec("npc."+kind,Vector3(1.5,2.8,1.9) if apex else Vector3(.68,1.8,.5),
			Color("7f4731" if apex else ("90b252" if kind=="glowing_one" else "816453")),kind)
		if apex:
			spec.ls_tag = "LS-CE7566734D"
		spec.instance_id = key
		var actor: CharacterBody3D = game.spawn_enemy("deathclaw" if apex else "ghoul",pos,"",spec)
		actor.set_meta("unique_sector",id)
		threats[id].append(actor)


# Match ordinary encounter visibility: terrain and solid structures obstruct contact.
func vehicle_reachable(enemy: CharacterBody3D) -> bool:
	var hull := game.car.get_child(0) as CollisionShape3D
	if not hull:
		return false
	return game.ray(enemy.global_position+Vector3.UP,hull.global_position,[enemy.get_rid(),game.player.get_rid()]).get("collider")==game.car


func update(at: Vector3, dt: float) -> void:
	if seed_used!=game.progress.corridor_seed:
		reset()
	elapsed += dt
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
			if game.car.driving and delta.length()<3.4 and vehicle_reachable(enemy):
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
