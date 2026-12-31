extends "res://tests/mutant_lab/range.gd"
## A reversible impact on the selected, externally verified body in the FPS
## range. No loadout, action library, campaign actor or damage is implied.

const Surface = preload("res://tests/mutant_lab/skin_query.gd")
# Public source identity from #101. The importer still independently
# verifies the supplied file. All other subjects retain the plain viewer.
const SELECTED := "1f3986606d243648b76fc0c598a5b3bb87d93fd55f7ac4bc3a64e8814403c1fe"
const JOINTS := [&"CC_Base_Waist_033", &"CC_Base_Spine01_034", &"CC_Base_Spine02_035", &"CC_Base_NeckTwist01_036"]
const LAG := [0.065, 0.032, 0.0, 0.045]
const BEND := [2.0, 2.5, 3.5, -3.0]
const FINISH := 0.70

var joints := PackedInt32Array()
var surface: Surface
var requested := false
var since_contact := INF
var age: float:
	get:
		return since_contact if since_contact >= 0.0 and since_contact < FINISH else -1.0
var bend_axis := Vector3.ZERO
var twist := 0.0


func _ready() -> void:
	super()
	if not animator or cast.source_digest != SELECTED or clips.size() != 1 or clips[0] != "Motion":
		return
	if cast.binds != 102 or cast.skeleton.get_bone_count() != 201 or cast.vertices != 4032 or cast.triangles != 7042:
		return
	var chain := PackedInt32Array()
	for label in JOINTS:
		var joint := cast.skeleton.find_bone(label)
		if joint < 0:
			return
		# The source has one scale compensation node per spine control.
		var parent := cast.skeleton.get_bone_parent(joint)
		if parent < 0 or (not chain.is_empty() and cast.skeleton.get_bone_parent(parent) != chain[-1]):
			return
		chain.append(joint)
	joints = chain
	sample(elapsed)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_F and event.pressed and not event.echo:
		if not frozen and age < 0 and not joints.is_empty():
			requested = true
		return
	super(event)


func _physics_process(delta: float) -> void:
	super(delta)
	if not requested:
		return
	requested = false
	if frozen or not player.camera.is_current():
		return
	if not surface:
		var query := Surface.new()
		if not query.setup(visual, cast.skeleton, cast.meshes):
			return
		surface = query
	var eye := player.camera.get_camera_transform()
	var end := eye.origin - eye.basis.z * 24.0
	var ray := PhysicsRayQueryParameters3D.create(eye.origin, end, 1, [player.get_rid(), body.get_rid()])
	var cover := get_world_3d().direct_space_state.intersect_ray(ray)
	var hit := surface.shot(body, eye.origin, end, cover)
	if hit.get("collider") != body:
		return
	var away := visual.global_basis.inverse() * -eye.basis.z
	away.y = 0.0
	if away.is_zero_approx():
		return
	away = away.normalized()
	bend_axis = Vector3.UP.cross(away)
	twist = clampf(visual.to_local(hit.position).cross(away).y / 0.65, -1.0, 1.0)
	since_contact = 0.0


func play(index: int) -> void:
	requested = false
	since_contact = INF
	super(index)


func step_frame(direction: int) -> void:
	# Match the viewer's snap to a 60 Hz sample. Keep the last impact's
	# clock outside its active window so stepping back restores the pose.
	var next := (roundi(elapsed * Cast.RATE) + direction) / Cast.RATE
	since_contact += next - elapsed
	super(direction)


func _process(delta: float) -> void:
	if not frozen:
		since_contact += rate * delta
	super(delta)


func sample(seconds: float) -> void:
	# Seek Motion first every time. Nothing accumulates across pauses,
	# material changes or repeated seeks to the same frame.
	super(seconds)
	if joints.is_empty():
		return
	readout.title = "Base only · " + ("Impact" if age >= 0 else clips[selected])
	readout.help = "F  Test impact      " + readout.help
	if age < 0:
		return
	var rig := cast.skeleton
	for i in joints.size():
		# Chest yields first. The waist follows and the neck counterbalances
		# before a small return through rest. Hips and feet stay authored.
		var t: float = age - LAG[i]
		var pulse := smoothstep(0.0, 0.11, t) * (1.0 - smoothstep(0.11, 0.39, t))
		pulse -= 0.14 * smoothstep(0.28, 0.43, t) * (1.0 - smoothstep(0.43, 0.63, t))
		var joint := joints[i]
		var parent := rig.get_bone_global_pose(rig.get_bone_parent(joint))
		var basis := (rig.global_basis * parent.basis).orthonormalized().inverse() * visual.global_basis
		var angle := deg_to_rad(BEND[i]) * pulse
		var tilt := Quaternion((basis * bend_axis).normalized(), angle)
		var turn := Quaternion((basis * Vector3.UP).normalized(), angle * twist * 0.75)
		rig.set_bone_pose_rotation(joint, (turn * tilt * rig.get_bone_pose_rotation(joint)).normalized())
	rig.force_update_all_bone_transforms()
