extends NavigationRegion3D

# Raids on the yard: who comes, down which gate, and when it is over. How each one fights is in actors/.
# A finished scripted raid names itself here.
signal raid_done(label: String)

var game
var yard
var waves: Array
var active := false
var completed := 0
var attackers := []
var shots := 0
var lanes: Array
var routes := []
var squad: Squad
var label := ""
# A scripted raid leaves the count of finished waves alone unless asked.
var counted := true
var scripted := false
var siege: Siege
var arrival: Arrival


func _ready() -> void:
	yard = get_parent()
	game = yard.game
	squad = Squad.new(self,game)
	siege = Siege.new(self)
	arrival = Arrival.new(self)
	waves = game.data("enemies/roundhouse_waves").waves
	Arrival.warm(game.enemies,waves)
	lanes = game.data("zones/roundhouse_greybox").yard.lanes.duplicate(true)
	# Raiders gather outside the ring, not in its gates.
	for i in lanes.size():
		var gate: Dictionary = game.plots.plan.yard.entries[i]
		lanes[i].merge(gate,true)
		lanes[i].entry = gate.path[0]
		lanes[i].via = gate.path.slice(1)
	# Separate walkable strips keep each assault in its freight aisle.
	var mesh := NavigationMesh.new()
	var vertices := PackedVector3Array()
	for lane in lanes:
		var points := way(lane)
		for n in points.size():
			var before: Vector3 = (points[n]-points[maxi(n-1,0)]).normalized()
			var after: Vector3 = (points[mini(n+1,points.size()-1)]-points[n]).normalized()
			var side := (before+after).normalized().cross(Vector3.UP)*.85
			if n>0:
				var j := vertices.size()-2
				mesh.add_polygon(PackedInt32Array([j,j+1,j+3,j+2]))
			vertices.append_array([points[n]-side,points[n]+side])
	mesh.vertices = vertices
	navigation_mesh = mesh
	# The shed, wrecks and clutter join the yard at the end of this frame.
	map_yard.call_deferred()


# Lane traffic keeps to layer 1 and switches to this map for pursuit at the apron.
func map_yard() -> void:
	var pursuit := NavigationRegion3D.new()
	pursuit.navigation_layers = 2
	var surface := NavigationMesh.new()
	surface.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	surface.agent_height = 2
	surface.agent_radius = .5
	surface.agent_max_climb = .5
	# By now the open country is there too, far more than anyone walks on foot.
	surface.filter_baking_aabb = AABB(Vector3(-96,-4,-96),Vector3(192,20,192))
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(surface,source,game.get_parent())
	mark_solid_stack_floor(source)
	NavigationServer3D.bake_from_source_geometry_data(surface,source)
	pursuit.navigation_mesh = surface
	add_child(pursuit)


# Exclude ground inside every solid authored stack, while preserving roof navigation.
func mark_solid_stack_floor(source: NavigationMeshSourceGeometryData3D) -> void:
	for row in game.cover_stacks:
		# assets/props/yard.py: container() solid core, 6 m long and 2.34 m wide.
		var x: float = row[0]
		var z: float = row[1]
		var hx := 1.17 if row[2] else 3.0
		var hz := 4.17-hx
		source.add_projected_obstruction(PackedVector3Array([Vector3(x-hx,0,z-hz),Vector3(x+hx,0,z-hz),Vector3(x+hx,0,z+hz),Vector3(x-hx,0,z+hz)]),-.25,1.,false)


# A lane's corners, from where raiders gather to the apron.
func way(lane: Dictionary) -> Array:
	return ([lane.entry]+lane.via+[lane.end]).map(func(point): return ground(point))


func ground(point: Array) -> Vector3:
	return Vector3(point[0],0,point[1])


func counts() -> Array:
	var totals := [0,0,0]
	for enemy in attackers:
		if is_instance_valid(enemy) and game.targets.has(enemy):
			totals[enemy.get_meta("lane")] += 1
	return totals


# Word gets round. Every post built beyond the first two brings more of the rank and file, never more bosses.
func heavier(groups: Array) -> Array:
	var more := minf(1.0+.12*maxi(0,game.plots.guards.posted(game.plots)-2),2.0)
	return groups.map(func(group): return group if group.enemy_id in Squad.LEADERS else group.merged({"count":roundi(int(group.count)*more)},true))


func start_wave() -> bool:
	if active or completed>=waves.size():
		return false
	label = ""
	if not begin(heavier(waves[completed].groups),[]):
		return false
	game.notify("Wave %d   ·   %s" % [completed+1,waves[completed].get("title","Front + East + West")])
	return true


# A raid the story writes. Groups are rows of roundhouse_waves.json, each with an optional "lane" (0 east, 1 west,
# 2 front) and "delay" in seconds. lane_filter lists the lanes, by number or gate name, that everyone else may use.
func start_custom(groups: Array, lane_filter := [], title := "", counts_as_wave := false) -> bool:
	var open := []
	for i in lanes.size():
		if i in lane_filter or float(i) in lane_filter or lanes[i].name in lane_filter:
			open.append(i)
	if active:
		return false
	label = title
	if not begin(groups,open):
		return false
	counted = counts_as_wave
	scripted = true
	return true


func begin(groups: Array, open: Array) -> bool:
	if active or game.hp<=0 or groups.is_empty():
		return false
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return false
	routes.clear()
	for lane in lanes:
		var start := ground(lane.entry)
		var end := ground(lane.end)
		var path := NavigationServer3D.map_get_path(map,start,end,true)
		if path.size()<2 or path[0].distance_to(start)>.05 or path[-1].distance_to(end)>.05:
			return false
		routes.append(path)
	squad = Squad.new(self,game)
	counted = true
	scripted = false
	if open.is_empty():
		open = range(lanes.size())
	siege.begin()
	arrival.clear()
	send(groups,open)
	arrival.herald(open)
	active = true
	return true


# Put a list of groups on the lanes, spread out so nobody starts inside anybody.
func send(groups: Array, open: Array, first := 0) -> void:
	var queue := [0,0,0]
	var index := 0
	for group in groups:
		for i in int(group.count):
			var lane := int(group.get("lane",open[(index+completed)%open.size()]))
			var row := {"group":group,"lane":lane,"out":Arrival.NEARER.get(label,Arrival.OUT),"due":Engine.get_physics_frames()+first+queue[lane]*30+roundi(float(group.get("delay",0))*60)}
			if index<Arrival.FIRST and first==0:
				arrival.bring(row)
			else:
				arrival.queue(row)
			queue[lane] += 1
			index += 1


# Answer to a whistle: more of them, from the gate furthest from the player.
func reinforce(groups: Array) -> void:
	if not active:
		return
	var far := range(lanes.size())
	far.sort_custom(func(a,b): return game.player.position.distance_to(routes[a][0])>game.player.position.distance_to(routes[b][0]))
	send(groups,far.slice(0,2),40)


func route_between(from: Vector3, to: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(get_world_3d().navigation_map,from,to,true,2)


func advance(enemy: CharacterBody3D) -> void:
	if int(enemy.get_meta("wait"))>0:
		enemy.set_meta("wait",int(enemy.get_meta("wait"))-1)
		return
	show_up(enemy)
	var cooldown := maxi(0,int(enemy.get_meta("attack"))-1)
	enemy.set_meta("attack",cooldown)
	var brain = enemy.get_node("Brain")
	# Consume the existing stagger before either player or structure actions.
	if brain.stagger>0:
		brain.act()
		return
	for point in yard.placed.keys():
		var body: StaticBody3D = yard.placed[point]
		var touching := enemy.position.distance_to(point)<1.1
		if body.get_meta("piece")=="boxcar_gate":
			touching = body.in_reach(enemy.global_position)
		if touching:
			if cooldown==0:
				brain.enter("attack")
				var hp := int(body.get_meta("hp"))-int(game.enemies[enemy.get_meta("enemy")].game_damage)
				body.set_meta("hp",hp)
				if hp<=0:
					yard.remove_piece(point)
				enemy.set_meta("attack",45)
			return
	if not brain.act():
		pursue(enemy)


func show_up(enemy: CharacterBody3D) -> void:
	enemy.visible = true
	enemy.collision_layer = 1
	if squad and not enemy.get_node("Brain").squad:
		squad.enlist(enemy.get_node("Brain"))


# Down the lane until someone sees the player or it runs out, then over open ground.
func pursue(enemy: CharacterBody3D) -> void:
	if siege.lead(enemy):
		return
	var brain = enemy.get_node("Brain")
	var ploy: Ploy = brain.ploy
	if enemy.has_meta("pursuing") or brain.eyes.sees or int(enemy.get_meta("next"))>=enemy.get_meta("path").size() \
			or squad.known.distance_to(enemy.position)<20:
		var arrived: bool = brain.legs.go(ploy.destination(),ploy.pace,ploy.weave)
		# An unobserved rumour may already be within the arrival radius. Legs.go
		# returns before creating pursuit state in that case; begin the ordinary
		# search on the next tick instead of standing until a new rumour.
		if arrived and not brain.eyes.sees and squad.fresh>=Squad.LOST and not enemy.has_meta("pursuing") and not enemy.has_meta("job"):
			enemy.set_meta("pursuing",true)
	else:
		brain.legs.follow(maxf(ploy.pace,Arrival.pace(brain.spec)) if enemy.has_meta("coming") else ploy.pace,ploy.weave)


func track(body: StaticBody3D) -> void:
	var yaw: Node3D = body.get_meta("yaw")
	var pitch: Node3D = body.get_meta("pitch")
	var origin := pitch.global_position
	var best: float = 12.0+game.progress.bonus("turret_range")
	var target: CharacterBody3D
	for enemy in attackers:
		if not game.targets.has(enemy) or not enemy.visible:
			continue
		var center := Creatures.middle(enemy)
		if origin.distance_to(center) >= minf(best,Weather.reach(12.0+game.progress.bonus("turret_range"),enemy.position)):
			continue
		if game.ray(origin,center,[body.get_rid()]).get("collider") == enemy:
			best = origin.distance_to(center)
			target = enemy
	var remaining := maxi(0,int(body.get_meta("cooldown"))-1)
	body.set_meta("cooldown",remaining)
	if target:
		var aim := Creatures.middle(target)
		yaw.look_at(Vector3(aim.x,yaw.global_position.y,aim.z))
		pitch.look_at(aim)
		if remaining==0:
			game.hurt(target,int(yard.specs.auto_turret.defense_rating)+game.progress.bonus("turret"))
			body.set_meta("cooldown",18)
			shots += 1
			game.audio.cue("combat.turret_spinup")
			PlotGuards.gunfire(game,pitch,aim)


func _physics_process(_delta: float) -> void:
	if not active:
		Arrival.gather()
		return
	squad.tick()
	arrival.step()
	for enemy in attackers.duplicate():
		if not is_instance_valid(enemy) or not game.targets.has(enemy):
			attackers.erase(enemy)
		else:
			advance(enemy)
	for body in yard.placed.values():
		if body.has_meta("yaw") and body.get_meta("powered",false):
			track(body)
	if attackers.is_empty() and arrival.rows.is_empty():
		finish()


func finish() -> void:
	active = false
	siege.mend()
	if counted:
		completed += 1
	if not scripted:
		game.notify("Wave %d clear%s" % [completed,GunShelf.wave_news(game,counted)])
	raid_done.emit(label)
