extends SceneTree
# Can a player walk to, see and use every paper, fixture and person in the yard and Temple, and can the truck get out?
# LONESTAR_FIRST_WATCH=0 LONESTAR_FRONT=1 godot --headless --path src --fixed-fps 60 -s res://tests/reach_audit.gd
const STEP := .5
const LO := Vector2(-62,-62)
const HI := Vector2(206,126)
var game
var grid := AStarGrid2D.new()
var wide := AStarGrid2D.new()
var high := {}
var bad := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	for i in 20:
		await physics_frame
	print("REACH freight layout ready: ",YardMoves.ready())
	# Stand in town first, so its ground is streamed in.
	game.player.position = Vector3(140,game.town.streets.height(140,60)+.1,60)
	game.corridor.refresh(game.player.position)
	for i in 240:
		await physics_frame
	var t := Time.get_ticks_msec()
	survey()
	print("REACH surveyed %s cells in %d ms" % [grid.region.size,Time.get_ticks_msec()-t])
	var start := cell(Vector2(-1,11))
	var seen := flood(grid,start)
	print("REACH %d cells on foot from the turntable" % seen.size())
	for row in game.fixtures.rows:
		if row.at[2]<-200:
			continue
		var body: Node3D = game.fixtures.here.get(row.id)
		var made := false
		if not is_instance_valid(body):
			if row.get("hidden",false):
				continue
			body = game.fixtures.raise(row)
			made = true
			await physics_frame
			await physics_frame
		look(seen,row.id,body,body.find_children("*","CollisionShape3D",true,false)[0].global_position)
		if made:
			body.queue_free()
			await physics_frame
	for row in game.people.cast:
		for i in row.spots.size():
			var at: Array = row.spots[i].at
			if absf(at[1])>200:
				continue
			var ground := height(at[0],at[1])
			look(seen,"%s spot %d" % [row.id,i],null,Vector3(at[0],ground+1.0,at[1]))
	# The truck: two metres wide, so a probe that wide has to fit all the way.
	var home := cell(Vector2(game.car.HOME.x,game.car.HOME.z))
	var drive := flood(wide,nearest_free(wide,home))
	for goal in [["the road to Temple",Vector2(101,80)],["the east road",Vector2(56,35)],["Pilar's first pole",Vector2(10,62)],["the front corridor",Vector2(0,45)],["the turntable",Vector2(0,8)]]:
		var there := nearest_free(wide,cell(goal[1]))
		report(drive.has(there),"truck from its bay to %s" % goal[0],"")
	for entry in game.plots.plan.yard.entries:
		print("REACH entry ",entry)
		for p in entry.path:
			var c := cell(Vector2(p[0],p[1]))
			if grid.is_in_boundsv(c):
				print("   ",p," foot ",seen.has(nearest_free(grid,c))," truck ",drive.has(nearest_free(wide,c)))
	print("REACH_RESULT bad=",bad)
	quit(0)


func report(ok: bool, what: String, more: String) -> void:
	bad += int(not ok)
	print("REACH_OK " if ok else "REACH_BAD ",what," ",more)


func height(x: float, z: float) -> float:
	var plan := 0.0 if absf(x)<90 and absf(z)<90 else float(game.town.streets.height(x,z))
	var hit: Dictionary = game.ray(Vector3(x,plan+1.3,z),Vector3(x,plan-3,z),[game.player.get_rid(),game.car.get_rid()])
	return hit.position.y if hit else plan


func survey() -> void:
	for g in [grid,wide]:
		g.region = Rect2i(0,0,int((HI.x-LO.x)/STEP)+1,int((HI.y-LO.y)/STEP)+1)
		g.cell_size = Vector2.ONE*STEP
		g.offset = LO
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.update()
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var man := query(.34,1.35)
	var truck := query(1.15,2.3)
	for z in grid.region.size.y:
		for x in grid.region.size.x:
			var p := LO+Vector2(x,z)*STEP
			var h := height(p.x,p.y)
			var plan := 0.0 if absf(p.x)<90 and absf(p.y)<90 else float(game.town.streets.height(p.x,p.y))
			high[Vector2i(x,z)] = h
			man.transform.origin = Vector3(p.x,h+1.06,p.y)
			truck.transform.origin = Vector3(p.x,h+1.55,p.y)
			var raised := h>plan+.7
			grid.set_point_solid(Vector2i(x,z),raised or solid(space,man))
			wide.set_point_solid(Vector2i(x,z),raised or solid(space,truck))


func query(radius: float, tall: float) -> PhysicsShapeQueryParameters3D:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = CapsuleShape3D.new()
	q.shape.radius = radius
	q.shape.height = maxf(tall,radius*2)
	q.collision_mask = 1
	q.exclude = [game.player.get_rid(),game.car.get_rid()]
	return q


func solid(space: PhysicsDirectSpaceState3D, q: PhysicsShapeQueryParameters3D) -> bool:
	return space.intersect_shape(q,4).any(func(h): return not h.collider is CharacterBody3D)


func cell(p: Vector2) -> Vector2i:
	return Vector2i(((p-LO)/STEP).round())


func nearest_free(g: AStarGrid2D, c: Vector2i) -> Vector2i:
	for r in 9:
		for dz in range(-r,r+1):
			for dx in range(-r,r+1):
				var n := c+Vector2i(dx,dz)
				if g.is_in_boundsv(n) and not g.is_point_solid(n):
					return n
	return c


func flood(g: AStarGrid2D, from: Vector2i) -> Dictionary:
	var seen := {from:true}
	var edge := [from]
	while edge:
		var c: Vector2i = edge.pop_back()
		for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var n: Vector2i = c+d
			if not seen.has(n) and g.is_in_boundsv(n) and not g.is_point_solid(n) and absf(high[n]-high[c])<.45:
				seen[n] = true
				edge.append(n)
	return seen


# A reachable cell with the thing in plain sight within arm's length of the E key.
func look(seen: Dictionary, name: String, body: Node3D, center: Vector3) -> void:
	var c := cell(Vector2(center.x,center.z))
	var near := INF
	var blocks := {}
	for dz in range(-8,9):
		for dx in range(-8,9):
			var n := c+Vector2i(dx,dz)
			if not seen.has(n):
				continue
			var p := LO+Vector2(n)*STEP
			var eye := Vector3(p.x,high[n]+1.65,p.y)
			if eye.distance_to(center)>3.4:
				continue
			near = minf(near,eye.distance_to(center))
			var hit: Dictionary = game.ray(eye,eye+eye.direction_to(center)*3.5,[game.player.get_rid()])
			if body!=null and hit.get("collider")==body:
				report(true,name,"")
				return
			if body==null and (hit.is_empty() or hit.collider is CharacterBody3D or eye.distance_to(hit.position)>eye.distance_to(center)-.35):
				report(true,name,"")
				return
			if hit:
				blocks[str(hit.collider.name)] = blocks.get(str(hit.collider.name),0)+1
	report(false,name,"at %s, nearest standing point %.1f m, in the way: %s" % [center,near,blocks])
