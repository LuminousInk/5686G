extends SceneTree
# Deterministic isolated collision fixture for the actual Footpath source.
# This is not an owner world or campaign playtest.
const Footpath := preload("res://first_watch/play/footpath.gd")
var passed := 0
var failed := 0
var fixture := Node3D.new()
var trail := Footpath.new()


func _initialize() -> void:
	call_deferred("run")


func expect(value: bool, label: String) -> void:
	if value:
		passed+=1
		print("FOOTPATH_INITIAL_CONTACT PASS ",label)
	else:
		failed+=1
		print("FOOTPATH_INITIAL_CONTACT FAIL ",label)


func box(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer=1
	body.collision_mask=0
	var collider := CollisionShape3D.new()
	var geometry := BoxShape3D.new()
	geometry.size=size
	collider.shape=geometry
	body.add_child(collider)
	fixture.add_child(body)
	body.position=at
	return body


func sync_physics() -> void:
	await physics_frame
	await physics_frame


func overlap_count(at: Vector2) -> int:
	trail.shape.transform=Transform3D(Basis.IDENTITY,trail._point(at))
	trail.shape.motion=Vector3.ZERO
	return trail.space.intersect_shape(trail.shape,16).size()


func run() -> void:
	root.add_child(fixture)
	# A 2.07m wide box has face x=1.035. A real .32-radius player
	# can touch it at x=1.355 while the .332 guide slightly overlaps.
	box(Vector3(0,.89,0),Vector3(2.07,1.78,4.58))
	trail.shape.shape=CapsuleShape3D.new()
	trail.shape.shape.height=1.697
	trail.shape.shape.radius=.332
	trail.shape.collision_mask=1
	trail.shape.exclude=[]
	await sync_physics()
	trail.space=fixture.get_world_3d().direct_space_state
	var at:=Vector2(1.355,0)
	expect(overlap_count(at)==1,"single initial guide-only contact actually detected")
	# The old unguarded cast is the regression signature, not a proposed route.
	trail.shape.motion=trail._point(Vector2(-2.4,0))-trail._point(at)
	var old:=trail.space.cast_motion(trail.shape)
	expect(old.size()>=1 and old[0]>.998,"actual raw cast ignores initial overlap (old false shortcut)")
	expect(not trail._clear(at,Vector2(-2.4,0)),"inward shortcut through initially overlapping body rejected")
	expect(trail._clear(at,Vector2(2.0,0)),"short outward escape then clear motion accepted")
	expect(not trail._clear(at,Vector2(1.355,.8)),"tangential contact cannot masquerade as outward escape")
	expect(overlap_count(Vector2(1.15,0))==1 and not trail._clear(Vector2(1.15,0),Vector2(2.0,0)),"deep overlap cannot escape beyond .18m bound")
	expect(not trail._clear(Vector2(-2.4,0),Vector2(2.4,0)),"ordinary non-overlap inward cast remains blocked")
	expect(trail._clear(Vector2(4,3),Vector2(5,3)),"ordinary non-overlap clear path unchanged")
	expect(trail._clear(at,Vector2(1.30,0),.1),"no motion required inside existing stop distance")
	# A second body initially overlaps a guide between two faces.
	var second:=box(Vector3(1.955,.89,0),Vector3(1.0,1.78,1.0))
	await sync_physics()
	expect(overlap_count(at)==2,"two simultaneous contacts actually detected")
	expect(not trail._clear(at,Vector2(2.4,0)),"multiple initial contacts rejected")
	second.queue_free()
	await sync_physics()
	# A later blocker still stops the outward cast after the short escape.
	second=box(Vector3(2.3,.89,0),Vector3(.5,1.78,1.0))
	await sync_physics()
	expect(overlap_count(at)==1 and not trail._clear(at,Vector2(3.0,0)),"later separate blocker still stops outward path")
	second.queue_free()
	await sync_physics()
	# Compose the actual service points hunk without bypassing the real casts.
	var authored: Array=[[-4.,0.],[-4.,4.]]
	trail.w={"book":{"aisles":authored}}
	trail._graph(PackedVector2Array([Vector2(-4,0),Vector2(-4,6),at]))
	expect(authored.size()==2,"service extras do not mutate authored aisles")
	expect(trail.graph.get_point_count()==3 and trail.survey.values().has(Vector2(-4,6)),"actual service extra deduplicated and graph contains clear point")
	expect(not trail.survey.values().has(at),"service extra in current collision excluded")
	var service_key: int=-1
	var authored_key: int=-1
	for key in trail.survey:
		if trail.survey[key]==Vector2(-4,6):service_key=key
		if trail.survey[key]==Vector2(-4,4):authored_key=key
	expect(service_key>=0 and authored_key>=0 and trail.graph.are_points_connected(service_key,authored_key),"service extra linked through actual same collision checks")
	# Diagnostic only, no target hardware claim or assertion on wall timing.
	var begin:=Time.get_ticks_usec()
	for i in 200:trail._clear(Vector2(4,3),Vector2(5,3))
	print("FOOTPATH_CLEAR_DIAGNOSTIC count=200 elapsed_usec=",Time.get_ticks_usec()-begin," fixture_only=true")
	print("FOOTPATH_INITIAL_CONTACT_RESULT ",passed,"/",failed," fixture_only=true")
	fixture.queue_free()
	await process_frame
	quit(0 if failed==0 else 2)
