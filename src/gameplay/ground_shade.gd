class_name GroundShade
extends MultiMeshInstance3D

# The phone renderer has no ambient occlusion, so feet, wheels, crates and parked
# cars look as if they hover. This darkens the ground right beside each one, shaped
# like its footprint and laid along the slope it stands on. One draw for the lot.
# The desktop renderer works this out for itself and never makes one of these.
const MOST := 40
const LOW := 16
const REACH := 26.0
# Physics ticks between looking for who is near, and between feeling for the ground.
const LOOK := 24
const FEEL := 6
const LIFT := .022
var game
# Each is [node, half size, reach past it, strength, last ground point, last up].
var near := []
# What never moves: [pose, half size, reach past it, strength].
var fixed := []
var tick := 0
var middle := Vector3.ZERO
var still := 0


static func under(session) -> void:
	if not Picture.simple():
		return
	var shade := GroundShade.new()
	shade.name = "GroundShade"
	shade.setup(session)
	session.add_child(shade)


func setup(session) -> void:
	top_level = true
	game = session
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://gameplay/ground_shade.gdshader")
	# Under glass, dust and every other see-through thing.
	paint.render_priority = -4
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The rows are spread about the player, so the node's own box means nothing.
	custom_aabb = AABB(Vector3.ONE*-REACH,Vector3.ONE*REACH*2)
	standing()


# Cars and freight left in Temple. A prop with no model has nothing to shade.
func standing() -> void:
	var town: Town = game.town
	for id in ["covered_car","utility_box","barrier","bench"]:
		var body := town.get_node_or_null(String(id).to_pascal_case())
		if body==null:
			continue
		for view in body.get_children():
			if view is MultiMeshInstance3D:
				var solid: Vector3 = Town.SOLID[id]
				for i in view.multimesh.instance_count:
					fixed.append([town.transform*view.multimesh.get_instance_transform(i),Vector2(solid.x,solid.z),.55 if id=="covered_car" else .28,.72 if id=="covered_car" else .55])
	for row in town.plan.freight:
		if row.size()<5 or row[4]==0:
			fixed.append([town.transform*town.container_base(row),Vector2(3.03,1.22),.6,.72])


func _physics_process(_delta: float) -> void:
	tick += 1
	if tick%LOOK==1:
		gather()
	draw()


func gather() -> void:
	var eye: Vector3 = game.player.global_position
	var kept := {}
	for row in near:
		if is_instance_valid(row[0]):
			kept[row[0]] = row
	near.clear()
	for body in game.targets:
		var form: Dictionary = Creatures.form(String(body.get_meta("enemy",""))) if is_instance_valid(body) else {}
		var wide: float = form.get("radius",.24)
		add(kept,body,Vector2(wide*.7,wide),.34+wide*.3,.55)
	if game.people:
		for id in game.people.here:
			add(kept,game.people.here[id],Vector2(.17,.2),.36,.52)
	if game.car:
		add(kept,game.car,Vector2(1.02,2.5),.6,.74)
	var fight = game.get_node_or_null("RoadFight")
	if fight:
		for car in fight.cars:
			add(kept,car,car.half,.55,.7)
	near.sort_custom(func(a,b): return a[0].global_position.distance_squared_to(eye)<b[0].global_position.distance_squared_to(eye))
	rest(eye)


# What stands still is only written when the player has had time to move.
func rest(eye: Vector3) -> void:
	middle = eye
	global_transform = Transform3D(Basis.IDENTITY,eye)
	still = 0
	var limit := most()-mini(near.size(),most()/2)
	for row in fixed:
		var at: Vector3 = row[0].origin
		if still<limit and at.distance_squared_to(eye)<REACH*REACH:
			put(still,at,row[0].basis.y.normalized(),row[0].basis.z,row[1],row[2],row[3]*smoothstep(REACH,REACH-5,at.distance_to(eye)))
			still += 1
	for piece: Vector3 in game.yard.placed:
		var body: Node3D = game.yard.placed[piece]
		var id := String(body.get_meta("piece",""))
		# Floors and frames sit flush and need none.
		if still>=limit or piece.distance_squared_to(eye)>196 or not BuildBook.SIZE.has(id) or id in BuildBook.FRAME or id.begins_with("kit_"):
			continue
		var size: Vector3 = BuildBook.SIZE[id]
		put(still,body.global_position,Vector3.UP,body.global_basis.z,Vector2(size.x,size.z)*.5,.3,.55)
		still += 1


static func most() -> int:
	return LOW if int(GameSettings.value("quality"))==0 else MOST


func add(kept: Dictionary, body, half: Vector2, reach: float, strength: float) -> void:
	if not is_instance_valid(body) or not body.is_visible_in_tree() or body.global_position.distance_squared_to(game.player.global_position)>REACH*REACH:
		return
	near.append(kept.get(body,[body,half,reach,strength,Vector3.INF,Vector3.UP]))


func draw() -> void:
	var limit := most()
	var n := still
	for i in near.size():
		var row: Array = near[i]
		if n>=limit:
			break
		if not is_instance_valid(row[0]):
			continue
		var at: Vector3 = row[0].global_position
		if (tick+i)%FEEL==0 or row[4]==Vector3.INF:
			feel(row,at)
		if not row[4].is_finite():
			continue
		# Slide along the last ground it felt, until it feels again.
		var up: Vector3 = row[5]
		var floor_y: float = row[4].y-((at.x-row[4].x)*up.x+(at.z-row[4].z)*up.z)/up.y
		# Gone once it is this far off the ground.
		var off := clampf(1-(at.y-floor_y)/.9,0,1)
		if off>0:
			put(n,Vector3(at.x,floor_y,at.z),up,row[0].global_basis.z,row[1],row[2],row[3]*off)
			n += 1
	multimesh.visible_instance_count = n


func feel(row: Array, at: Vector3) -> void:
	var own: Array = [row[0].get_rid()] if row[0] is CollisionObject3D else []
	var hit: Dictionary = game.ray(at+Vector3.UP*.7,at+Vector3.DOWN*1.5,own)
	row[4] = hit.position if hit else Vector3(INF,INF,INF)
	row[5] = hit.normal if hit and hit.normal.y>.5 else Vector3.UP


func put(i: int, at: Vector3, up: Vector3, ahead: Vector3, half: Vector2, reach: float, strength: float) -> void:
	var side := up.cross(ahead)
	if side.length_squared()<.0001:
		side = Vector3.RIGHT
	side = side.normalized()
	var size := (half+Vector2(reach,reach))*2
	write(i,Transform3D(Basis(side*size.x,up,side.cross(up)*size.y),at-middle+up*LIFT),Color(half.x,half.y,reach,strength))


func write(i: int, pose: Transform3D, made: Color) -> void:
	multimesh.set_instance_transform(i,pose)
	multimesh.set_instance_custom_data(i,made)
