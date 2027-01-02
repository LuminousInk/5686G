class_name Arrival
extends RefCounted

# How a raid turns up: siren, dust beyond the gate, birds off the roofs, then the bodies. Bodies are made a few at a
# time, well before they are due, so no single tick pays for a whole wave. A cleared yard gets a breath, not a nap.
const NOTICE := 210
const BREATH := 330
# Made on the spot; the rest follow one every GAP ticks.
const FIRST := 3
const GAP := 3
const BIRDS := 9
# They come over the rise beyond the gate, not out of thin air. Slow ones hurry until they are through it.
const OUT := 36.0
const NEARER := {"raid_prologue":24.0}
const HURRY := 3.6
# Nobody hurries past what his own legs can do, so the slow ones start nearer.
const STRETCH := 1.5
static var kept := {}
var host
var game
var rows := []
var tick := 0
var made := 0
var alarm := 0
var clouds := []
var flock: MultiMeshInstance3D
var flown := -1


func _init(defense) -> void:
	host = defense
	game = host.game


# Read the bodies from disk once, in the background, while nobody is shooting.
static func warm(enemies: Dictionary, waves: Array) -> void:
	var paths := {}
	for wave in waves:
		for group in wave.groups:
			paths[enemies[group.enemy_id].mesh_path] = true
	for path in paths:
		if not kept.has(path) and ResourceLoader.exists(path,"PackedScene"):
			kept[path] = null
			ResourceLoader.load_threaded_request(path,"PackedScene")


static func gather() -> void:
	for path in kept:
		if kept[path]==null and ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_LOADED:
			kept[path] = ResourceLoader.load_threaded_get(path)
			return


# How many times its own walk a body comes in at, and how much of the run-up that leaves it.
static func pace(spec: Dictionary) -> float:
	return clampf(HURRY/float(spec.speed),1.0,STRETCH)


static func share(spec: Dictionary) -> float:
	return minf(1.0,float(spec.speed)*STRETCH/HURRY)


func clear() -> void:
	rows.clear()
	alarm = 0


func queue(row: Dictionary) -> void:
	rows.append(row)


# Make one attacker, out of sight until its time comes.
func bring(row: Dictionary) -> void:
	var group: Dictionary = row.group
	var path: PackedVector3Array = host.routes[row.lane].duplicate()
	var way := (path[0]*Vector3(1,0,1)).normalized()
	var side := way.cross(Vector3.UP)*(made%5-2)*1.1
	made += 1
	path.insert(0,path[0]+way*row.out*share(game.enemies[group.enemy_id])+side)
	path.insert(1,path[1]+way*4+side*.6)
	var under: Dictionary = game.ray(path[0]+Vector3.UP*30,path[0]+Vector3.DOWN*10,[])
	path[0].y = under.position.y if under else 0.0
	var enemy: CharacterBody3D = game.spawn_enemy(group.enemy_id,path[0],group.get("mesh_path",""))
	if group.enemy_id=="ghoul":
		enemy.get_node("Brain").update_city_ghoul_support(under)
	enemy.set_meta("lane",row.lane)
	enemy.set_meta("path",path)
	enemy.set_meta("wait",maxi(0,row.due-Engine.get_physics_frames()))
	enemy.set_meta("next",1)
	enemy.set_meta("coming",true)
	enemy.set_meta("repath",0)
	enemy.set_meta("attack",0)
	enemy.visible = int(enemy.get_meta("wait"))==0
	enemy.collision_layer = 1 if enemy.visible else 0
	host.siege.assign(enemy,group)
	host.attackers.append(enemy)
	host.squad.enlist(enemy.get_node("Brain"))


func step() -> void:
	tick += 1
	if rows and tick%GAP==0:
		bring(rows.pop_front())
	fly()
	if tick%15:
		return
	var soonest := 9999
	var field := false
	var due := {}
	var approaching := []
	for enemy in host.attackers:
		if not is_instance_valid(enemy) or not game.targets.has(enemy):
			continue
		var wait := int(enemy.get_meta("wait"))
		if wait<=0:
			field = true
			if enemy.has_meta("coming") and int(enemy.get_meta("next"))>1:
				enemy.remove_meta("coming")
			continue
		soonest = mini(soonest,wait)
		if wait<NOTICE:
			due[enemy.get_meta("lane")] = enemy
			approaching.append(enemy)
	if not field and rows.is_empty() and soonest>BREATH and soonest<9999:
		for enemy in host.attackers:
			if is_instance_valid(enemy) and int(enemy.get_meta("wait"))>0:
				enemy.set_meta("wait",int(enemy.get_meta("wait"))-(soonest-BREATH))
	alarm = maxi(0,alarm-15)
	for lane in due:
		if tick%45==0:
			puff(host.routes[lane][0],2.0)
	if due and alarm==0:
		alarm = 600
		call_out(due.values(),approaching)


# The first of a raid: everything at once, so nobody can say they were not told.
func herald(open: Array) -> void:
	for lane in open:
		puff(host.routes[lane][0],2.6)
	birds(host.routes[open[-1]][0].move_toward(game.player.position,16))
	if game.score:
		game.score.bank.play("siren.raid",-9)


func call_out(coming: Array, approaching: Array = []) -> void:
	var boss := coming.any(func(e): return e.get_meta("enemy") in Squad.LEADERS)
	# Lane representatives still own the dust and horn warning. Use every
	# approaching body for a ghoul-only call, including mixed single lanes.
	var group := approaching if not approaching.is_empty() else coming
	var ghoul := group.all(func(e): return e.get_meta("enemy") in ["ghoul","ghoul_hardened"])
	var at: Vector3 = host.routes[coming[0].get_meta("lane")][0]
	var names := {}
	for enemy in coming:
		names[host.lanes[enemy.get_meta("lane")].name] = true
	game.notify("Dust   ·   "+" + ".join(names.keys()))
	birds(at.move_toward(game.player.position,16))
	if game.score:
		game.score.bank.at("vehicle.horn" if boss else ("ghoul.screech" if ghoul else "mutant.roar"),at.move_toward(game.player.position,20)+Vector3.UP*2,4,.5 if boss else .8)


# Slow clouds, kicked up again wherever they are wanted.
func puff(at: Vector3, size: float) -> void:
	clouds = clouds.filter(is_instance_valid)
	if clouds.size()<6:
		var fresh := VfxParts.puff(host,18,3.0,.7,2.6)
		fresh.one_shot = true
		fresh.explosiveness = .25
		fresh.color = Color(.93,.78,.58,.5)
		fresh.spread = 80
		fresh.initial_velocity_min = .8
		fresh.initial_velocity_max = 3.2
		fresh.mesh.material.emission_enabled = true
		fresh.mesh.material.emission_texture = VfxParts.haze()
		fresh.mesh.material.emission = Color(.93,.74,.5)
		fresh.mesh.material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		clouds.append(fresh)
	var cloud: CPUParticles3D = clouds.pop_front()
	clouds.append(cloud)
	cloud.global_position = at+Vector3.UP*.6
	cloud.scale = Vector3.ONE*size
	# In the shade it still shows the daylight round it.
	var hours = game.director.hours
	cloud.mesh.material.emission_energy_multiplier = lerpf(.42,.02,hours.now[8] if hours.now else 0.0)
	cloud.restart()


# Grackles. One mesh, one draw, two flapping triangles each.
func birds(at: Vector3) -> void:
	if not flock:
		flock = MultiMeshInstance3D.new()
		var mesh := SurfaceTool.new()
		mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side in [-1,1]:
			for point in [Vector3(0,0,-.16),Vector3(.34*side,.0,.05),Vector3(0,0,.16)]:
				mesh.add_vertex(point)
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color("14110f")
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mesh.set_material(paint)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = mesh.commit()
		many.instance_count = BIRDS
		flock.multimesh = many
		flock.custom_aabb = AABB(Vector3(-60,-5,-60),Vector3(120,60,120))
		host.add_child(flock)
	flock.global_position = at+Vector3.UP*3
	flock.show()
	flown = 0


func fly() -> void:
	if flown<0:
		return
	flown += 1
	if flown>420:
		flown = -1
		flock.hide()
		return
	var t := flown/60.0
	for i in BIRDS:
		var way := Vector3(cos(i*2.4),0,sin(i*2.4))
		var at := way*(1+t*(3.5+i%4))+Vector3(t*3,t*(2.2+(i%3)*.6),-t*2)
		var flap := sin(flown*.55+i*1.7)
		var pose := Basis.looking_at((way*(3.5+i%4)+Vector3(3,1.5,-2)).normalized())*Basis(Vector3.FORWARD,flap*.35)
		flock.multimesh.set_instance_transform(i,Transform3D(pose.scaled_local(Vector3(1-.45*absf(flap),1,1)),at))
