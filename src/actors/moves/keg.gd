class_name Keg
extends Node3D

# A thrown fuel barrel: a slow arc, a ring where it will land, and a bang that does not care whose side you are on.
const WIDE := 3.2
const FLIGHT := 58
var game
var brain
var from := Vector3.ZERO
var to := Vector3.ZERO
var tick := 0
var ring: MeshInstance3D


static func model(size: float) -> Node3D:
	var root := Node3D.new()
	var can := Visuals.mount(root,{"mesh_path":"res://archive/yard/barrel.gltf"})
	if not can:
		can = Visuals.mount(root,{"mesh_path":"res://afterstorm/cast/fuel.glb"})
	if can:
		can.scale = Vector3.ONE*size
		can.position.y = -.45*size
	else:
		var part := MeshInstance3D.new()
		part.mesh = CylinderMesh.new()
		part.mesh.top_radius = .3
		part.mesh.bottom_radius = .3
		part.mesh.height = .9
		root.add_child(part)
	var fuse := ShotFx.sprite(.45,Color("ff7a2a"),2.2)
	fuse.position.y = .5*size
	root.add_child(fuse)
	return root


static func throw(owner, start: Vector3, mark: Vector3) -> Keg:
	var keg := Keg.new()
	keg.game = owner.game
	keg.brain = owner
	keg.from = start
	keg.to = mark
	owner.game.add_child(keg)
	keg.add_child(model(1.15))
	keg.global_position = start
	keg.ring = Rings.make(Color("ff8a24"))
	owner.game.add_child(keg.ring)
	keg.ring.global_position = mark+Vector3.UP*.06
	keg.ring.scale = Vector3.ONE*WIDE
	return keg


func _physics_process(_delta: float) -> void:
	tick += 1
	var done := tick/float(FLIGHT)
	var next := from.lerp(to,done)+Vector3.UP*sin(done*PI)*(2.2+from.distance_to(to)*.12)
	var hit: Dictionary = game.ray(global_position,next,brain.squad.rids if is_instance_valid(brain) and brain.squad else [])
	rotation += Vector3(.16,.03,.05)
	ring.scale = Vector3.ONE*WIDE*(1+.06*sin(tick*.6))
	if hit and tick>6 or done>=1:
		burst(game,hit.position if hit else to,30,brain if is_instance_valid(brain) else null)
		queue_free()
		return
	global_position = next


func _exit_tree() -> void:
	if is_instance_valid(ring):
		ring.queue_free()


static func burst(session, at: Vector3, harm: int, owner = null, spare = null) -> void:
	Blast.at(session,at,WIDE,harm,false,spare)
	var man: Node3D = session.car if session.car.driving else session.player
	var gap: float = man.global_position.distance_to(at)
	if gap<WIDE:
		session.damage(roundi((owner.spec.game_damage if owner and owner.spec else 15)*lerpf(1.2,.5,gap/WIDE)))
