extends Area3D

# The furnished house has 30 cm risers and a step down onto the balcony.
# Both exceed the ordinary 12 cm floor snap. The two sensors are passive.
# The player still collides exclusively with the actual mesh.
var contacts := {}


func place(parent: Node3D,pose: Transform3D) -> void:
	name = "WalkupStairs"
	collision_layer = 0
	collision_mask = 1
	monitorable = false
	process_physics_priority = 1
	set_physics_process(false)
	var scale_factor := pose.basis.x.length()
	transform = Transform3D(pose.basis.orthonormalized(),pose.origin)
	zone(Vector3(-2.,2.28,3.94),Vector3(6.35,5.48,2.27),scale_factor)
	zone(Vector3(4.55,3.74,-2.2),Vector3(1.35,2.,3.),scale_factor)
	body_entered.connect(enter)
	body_exited.connect(leave)
	parent.add_child(self)


func zone(center: Vector3,span: Vector3,factor: float) -> void:
	var sensor := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = span*factor
	sensor.shape = box
	sensor.position = center*factor
	add_child(sensor)


func enter(body: Node3D) -> void:
	if body is FPSController:
		contacts[body] = 0
		set_physics_process(true)


func leave(body: Node3D) -> void:
	contacts.erase(body)
	if contacts.is_empty():
		set_physics_process(false)


func _physics_process(_delta: float) -> void:
	for player: FPSController in contacts:
		if player.is_on_floor():
			contacts[player] = 6
		elif player.velocity.y>0.:
			contacts[player] = 0
		elif contacts[player]>0:
			# A capsule can lose the first floor test on the rounded lip.
			# Retry for 100 ms after leaving a tread, never after a jump.
			contacts[player] -= 1
			var snap := player.floor_snap_length
			player.floor_snap_length = player.STEP
			player.apply_floor_snap()
			player.floor_snap_length = snap
