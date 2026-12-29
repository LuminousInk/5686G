extends StaticBody3D

const SIZE := Vector3(10.96,7.1,2.96)
const CLEAR := 5.2
const SILL := 3.94
const SLIDE := 2.69
const LEAVES := ["LeafLeft","LeafRight"]
var panels: Array[Node3D] = []
var rest: Array[Vector3] = []
var barrier: CollisionShape3D
var motion: Tween


func setup(resolver, spec: Dictionary, opened: bool) -> void:
	var key: Dictionary = resolver.spec("prop.boxcar_gate",SIZE,Color("427e7a"),spec.name)
	key.mesh_path = spec.mesh_path
	key.instance_id = "piece_%d_%d" % [position.x+27,position.z+31]
	var visual := Visuals.pivot(self,"VisualRoot")
	var path: String = resolver.lookup(key)
	key.mesh_path = path if path else spec.mesh_path
	var mounted = Visuals.mount(visual,key,LEAVES)
	resolver.tag(self,key,path if mounted else "")
	if not mounted:
		preload("res://gameplay/boxcar_skin.gd").new().build(visual)
	for nameplate in LEAVES:
		var panel := visual.find_child(nameplate,true,false) as Node3D
		panels.append(panel)
		rest.append(panel.position)
	for side in [-1,1]:
		hit(Vector3(2.82,SILL,2.10),Vector3(side*4.01,SILL*.5,-.10))
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(side*2.45,3.68,1.69)
		lamp.light_color = Color("ffad52")
		lamp.light_energy = 4.5
		lamp.omni_range = 5
		add_child(lamp)
	hit(Vector3(SIZE.x,SIZE.y-SILL,SIZE.z),Vector3(0,(SILL+SIZE.y)*.5,0))
	barrier = hit(Vector3(CLEAR,SILL-.08,.3),Vector3(0,SILL*.5,1.16))
	set_meta("opened",opened)
	barrier.disabled = opened
	for i in panels.size():
		panels[i].position = target(i,opened)


func hit(size: Vector3, at: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = at
	add_child(shape)
	return shape


func target(index: int, opened: bool) -> Vector3:
	return rest[index]+Vector3.RIGHT*(SLIDE*(2*index-1) if opened else 0.)


func moving() -> bool:
	return motion and motion.is_running()


func toggle() -> bool:
	if moving():
		return false
	var opening := not bool(get_meta("opened"))
	if not opening:
		# Never close on the buggy, a player or a wave crossing the threshold.
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = barrier.shape
		query.transform = barrier.global_transform
		query.exclude = [get_rid()]
		query.collision_mask = 1
		if not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
			return false
		barrier.disabled = false
	set_meta("opened",opening)
	motion = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	motion.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	for i in panels.size():
		motion.tween_property(panels[i],"position",target(i,opening),1.05)
	if opening:
		motion.finished.connect(func(): barrier.disabled = true)
	return true


func in_reach(at: Vector3) -> bool:
	var p := to_local(at)
	if absf(p.x)>SIZE.x*.5+.8:
		return false
	if absf(p.x)>CLEAR*.5-.7:
		return absf(p.z)<1.9
	return not barrier.disabled and absf(p.z-barrier.position.z)<.92
