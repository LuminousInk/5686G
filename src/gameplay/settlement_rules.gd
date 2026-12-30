extends RefCounted
# Shared placement, passage reservation and prospective saved chassis checks.
# Extracted without changing rules; settlement.gd retains public verb API.
var yard
var game: Variant:
	get: return yard.game
var specs: Dictionary:
	get: return yard.specs
var placed: Dictionary:
	get: return yard.placed
var hand: Variant:
	get: return yard.hand
var edit: Variant:
	get: return yard.edit
var support: Variant:
	get: return yard.support
var IDS: Array:
	get: return yard.IDS

func _init(owner) -> void:
	yard=owner

func grid_offset(id: String) -> Vector3:
	# Grid rows use the minimum cell. In-game placement uses the middle of the lane.
	var cells: Dictionary = specs[id].get("grid_cells",{"width":1,"depth":1})
	return Vector3((cells.width-1)*.5,0,(cells.depth-1)*.5)


func overlaps(a: Vector3, id: String, b: Vector3, other: String) -> bool:
	var reach := grid_offset(id)+grid_offset(other)
	return absf(a.x-b.x)<=reach.x and absf(a.z-b.z)<=reach.z


func size_of(id: String) -> Vector3:
	return BuildBook.SIZE[id]


# Why a piece cannot stand here, or an empty string.
func site(id: String, point: Vector3, restoring := false, turn := 0.0) -> String:
	if id=="boxcar_gate":
		return gate_site(point,restoring,turn)
	if id not in IDS or not point.is_finite():
		return "Outside build area"
	var flat := Vector2(point.x,point.z).length()
	if flat>31 or flat<8.6 or point.y<-.02 or point.y>14:
		return "Outside build area"
	if placed.size()>=BuildBook.LIMIT and not restoring and not hand.carried():
		return "Settlement is full"
	if not restoring and game.player.position.distance_to(point)>9.2:
		return "Out of reach"
	if point.distance_to(Vector3(26,0,0)) < 2:
		return "Breach reserved"
	# Retain the original conservative multi-cell gate reservation for legacy pieces.
	if not restoring and point.y<.02 and specs[id].has("grid_cells"):
		for at in placed:
			if at!=hand.carry and placed[at].get_meta("piece")=="boxcar_gate" and overlaps(point,id,at,"boxcar_gate"):
				return "Occupied"
	var other = support.clash(id,point,turn)
	if other:
		return "Blocked by "+str(specs[other.get_meta("piece")].name).to_lower()
	if BuildKits.has(id):
		var fault := BuildKits.ground(self,id,point,turn)
		if fault:
			return fault
	elif not support.held(id,point,turn):
		return "Requires level ground" if point.y<.02 else "Nothing holds it up"
	var world := obstruction(id,point,turn,restoring)
	if world:
		return world
	if not restoring and not hand.carried() and not edit.stock.has(id) and not game.bag.accepts(yard.cost(id)):
		return "Insufficient materials"
	return ""


func gate_site(point: Vector3, restoring := false, turn := 0.0) -> String:
	var id := "boxcar_gate"
	if absf(BuildBook.angle(turn))>.001:
		return "Boxcar gate faces the original passage"
	if not point.is_finite() or point.length()>31 or point.length()<8.6 or absf(point.y)>.02:
		return "Outside build area"
	if placed.size()>=BuildBook.LIMIT and not restoring and not hand.carried():
		return "Settlement is full"
	if not restoring:
		for other in placed:
			if other==hand.carry:continue
			var other_id:String=placed[other].get_meta("piece")
			if (other.y<.02 and specs[other_id].has("grid_cells") and overlaps(point,id,other,other_id)) or BuildBook.meet(BuildBook.boxes(id,point,0.),placed[other].get_meta("boxes")):
				return "Occupied"
	if not restoring and game.player.position.distance_to(point)>8.1:
		return "Out of reach"
	if point.distance_to(Vector3(26,0,0)) < 2:
		return "Breach reserved"
	var omitted: Array[RID] = []
	if restoring:
		# The live buggy will move to its saved pose after validation.
		omitted.append(game.car.get_rid())
		for old in placed.values():
			omitted.append(old.get_rid())
	var samples := [point]
	if id=="boxcar_gate":
		for x in [-5,5]:
			for z in [-1,1]:
				var edge := point+Vector3(x,0,z)
				if edge.length()>31 or edge.length()<8.6 or edge.distance_to(Vector3(26,0,0))<2:
					return "Keep towers inside the build area"
				samples.append(edge)
	for foot in samples:
		var below: Dictionary = game.ray(foot+Vector3.UP*.3,foot-Vector3.UP*.3,omitted)
		if below.is_empty() or below.collider.name != &"DepotYard" or absf(below.position.y)>.02 or below.normal.y < .98:
			if not restoring or not placed.has(point):
				return "Requires level ground"
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = size_of(id)
	query.shape = box
	query.transform = Transform3D(Basis.IDENTITY,point+Vector3.UP*(box.size.y*.5+.025))
	if hand.carried() and placed.has(hand.carry):
		omitted.append(placed[hand.carry].get_rid())
	query.exclude = omitted
	if restoring:
		var excluded: Array[RID] = omitted
		excluded.append(game.player.get_rid())
		for enemy in game.targets:
			excluded.append(enemy.get_rid())
		# Residents yield to the restored layout. Fixed speakers and scenery still block.
		for person in game.people.here.values():
			if is_instance_valid(person) and person is Person:
				excluded.append(person.get_rid())
		query.exclude = excluded
	if not yard.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
		return "Obstructed"
	if not restoring and not hand.carried() and not edit.stock.has(id) and not game.bag.accepts(yard.cost(id)):
		return "Insufficient materials"
	return ""


# The world itself, people and vehicles. Other pieces are compared by their own boxes.
func obstruction(id: String, point: Vector3, turn: float, restoring := false) -> String:
	var frame := id in BuildBook.FRAME or BuildKits.has(id)
	var excluded: Array[RID] = support.bodies()
	if restoring:
		excluded.append(game.player.get_rid())
		excluded.append(game.car.get_rid())
		for enemy in game.targets:
			excluded.append(enemy.get_rid())
		# Residents yield to the restored layout. Fixed speakers and scenery still block.
		for person in game.people.here.values():
			if is_instance_valid(person) and person is Person:
				excluded.append(person.get_rid())
	var query := PhysicsShapeQueryParameters3D.new()
	query.exclude = excluded
	query.collision_mask = 1
	var basis := Basis(Vector3.UP,deg_to_rad(turn))
	for part in BuildBook.parts(id):
		var size: Vector3 = part[1]
		var low: float = .36 if id=="foundation" and point.y<.1 else .025
		var box := BoxShape3D.new()
		box.size = Vector3(maxf(.04,size.x-(.2 if frame else 0.0)),size.y-(low if id=="foundation" else 0.0),maxf(.04,size.z-(.2 if frame else 0.0)))
		query.shape = box
		query.transform = Transform3D(basis,point+basis*part[0]+Vector3.UP*(low*.5 if id=="foundation" else low))
		for hit in yard.get_world_3d().direct_space_state.intersect_shape(query,4):
			if hit.collider!=game.player:
				return "Truck in the way" if hit.collider==game.car else "Someone is in the way" if hit.collider in game.targets else "No room here"
			if id not in BuildBook.DECKS or yard.step_up(id,point)<0:
				return "You are in the way"
	return ""


# Validate the prospective ordinary-piece boxes against the saved chassis, not
# against the transient live buggy. Boxcar passage policy stays unchanged.
func saved_car_clear(vehicle, rows: Array, atlas_pose := false) -> bool:
	var car = game.car
	# Claude TruckChassis has five rigid body boxes; the previous single
	# VehicleBody hull check would miss the raised cab/hood under upper decks.
	var hulls:Array[CollisionShape3D]=[]
	for child in car.get_children():
		if child is CollisionShape3D and not child.disabled:
			if not child.shape is BoxShape3D:
				return false
			hulls.append(child)
	if hulls.is_empty():
		return false
	var pose: Array = vehicle.pose.duplicate() if vehicle else [car.HOME.x,car.HOME.y,car.HOME.z,0,car.HOME_YAW,0]
	# Prewrite checks the exact encoded atlas pose; restore has already converted it.
	if atlas_pose and vehicle:
		var origin: Vector3 = game.corridor.position
		pose[1] += game.corridor.relief.grade(pose[0],pose[2])
		pose[0] += origin.x
		pose[2] += origin.z
	var body := Transform3D(Basis.from_euler(Vector3(pose[3],pose[4],pose[5]),car.rotation_order),Vector3(pose[0],pose[1],pose[2]))
	for row in rows:
		var id: String = row.building_id
		if not specs.has(id):
			return false
		if id=="boxcar_gate":
			continue
		var point:Vector3 = Vector3(row.x,row.y,row.z) if row.has("x") else Vector3(row.grid_x-32,0,row.grid_y-32)+grid_offset(id)
		var basis:=Basis(Vector3.UP,deg_to_rad(float(row.get("turn",0.))))
		for part in BuildBook.parts(id):
			var center:Vector3=part[0]
			var size:Vector3=part[1]
			var to_piece:=Transform3D(basis,point+basis*center).affine_inverse()
			for hull in hulls:
				var local:Transform3D=to_piece*body*hull.transform
				var half:Vector3=hull.shape.size*.5
				if boxes_overlap(local,half,Vector3.ZERO,size*.5):
					return false
	return true


# Separating-axis test for a rotated chassis and the actual axis-aligned
# construction collider. Allow 2 mm contact error for the saved .001 m/.0001 rad quantization.
static func boxes_overlap(chassis: Transform3D, half: Vector3, center: Vector3, other: Vector3) -> bool:
	var world := [Vector3.RIGHT,Vector3.UP,Vector3.BACK]
	var local := [chassis.basis.x,chassis.basis.y,chassis.basis.z]
	var axes := world+local
	for a in world:
		for b in local:
			axes.append(a.cross(b))
	for axis in axes:
		if axis.length_squared()<1e-10:
			continue
		var n: Vector3 = axis.normalized()
		var r1 := absf(n.dot(local[0]))*half.x+absf(n.dot(local[1]))*half.y+absf(n.dot(local[2]))*half.z
		var r2 := absf(n.x)*other.x+absf(n.y)*other.y+absf(n.z)*other.z
		if absf(n.dot(center-chassis.origin))>=r1+r2-.002:
			return false
	return true



