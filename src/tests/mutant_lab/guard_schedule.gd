extends RefCounted
## Schedule only equipped guard poses. A closer camera (including a zoom)
## may tighten the interval. It can never slow updates near the player.

const CHEST := Vector3(0, 1.4, 0)
const TAN_30 := 0.5773502691896257  # Reference vertical field of view is 60 degrees.

var row := 0
var last := -1
var last_drawn := -1
var last_offset := 0
var eye_id := 0
var spacing := 1
var sampled := 0
var held := 0


static func interval(distance: float) -> int:
	if distance < 7.0:
		return 1
	if distance < 11.0:
		return 2
	return 3 if distance < 16.0 else 4


static func effective(distance: float, body: Vector3, eye: Camera3D) -> float:
	if not eye or distance < 7.0:
		return distance
	if eye.projection != Camera3D.PROJECTION_PERSPECTIVE:
		return 0.0
	var tangent := tan(deg_to_rad(eye.fov * 0.5))
	if eye.keep_aspect == Camera3D.KEEP_WIDTH:
		var aspect := eye.get_viewport().get_visible_rect().size.aspect()
		if not is_finite(aspect) or aspect <= 0.0:
			return 0.0
		tangent /= aspect
	var range_to_eye := eye.get_camera_transform().origin.distance_to(body + CHEST)
	return minf(distance, range_to_eye * minf(tangent / TAN_30, 1.0))


func due(tick: int, offset: int, distance: float, body: Node3D, seam: bool) -> bool:
	var eye := body.get_viewport().get_camera_3d()
	var current := eye.get_instance_id() if eye else 0
	var every := interval(effective(distance, body.global_position, eye))
	# Re-evaluate immediately after a camera cut, reset, time jump, change
	# of distance band or a change in the equipped idle's start point.
	var fresh := last < 0 or tick != last + 1 or spacing != every or eye_id != current or last_offset != offset
	last = tick
	last_offset = offset
	spacing = every
	eye_id = current
	if fresh or seam or (tick + row) % every == 0 or tick - last_drawn >= every:
		last_drawn = tick
		sampled += 1
		return true
	held += 1
	return false
