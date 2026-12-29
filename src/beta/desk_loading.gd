extends RefCounted
# Loading overlay input and geometry share one physical-sized touch target.
const GEOMETRY = preload("res://beta/desk_touch_geometry.gd")

static func touch_loading() -> bool:
	return Front.touch or OS.has_feature("mobile") or OS.get_environment("LONESTAR_TOUCH")!="" or (OS.has_feature("web") and OS.has_feature("owner_preview") and OS.has_feature("owner_web"))

static func cancel_target(desk: Control) -> Rect2:
	var frame := GEOMETRY.window_metrics(desk)
	var k: Vector2 = frame.scale if frame.valid else Vector2.ONE
	var gap := Vector2(12,12)/k
	var extent := Vector2(minf(256.,desk.size.x*k.x-24.),52.)/k
	return Rect2(Vector2((desk.size.x-extent.x)*.5,desk.size.y-gap.y-extent.y),extent)

static func draw_cancel_target(desk) -> void:
	var r := cancel_target(desk)
	desk.draw_rect(r,desk.INK)
	desk.draw_rect(r,desk.GOLD,false,2.)
	var points := maxi(12,roundi(r.size.y*.35))
	var caption := "CANCEL TRAVEL"
	var w: float = desk.HEAVY.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x
	desk.label(r.get_center().x-w*.5,r.get_center().y+points*.35,caption,points,desk.GOLD)

static func cancel_pressed(desk: Control,event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		return true
	if not touch_loading():
		return false
	var pointer := Vector2.INF
	if event is InputEventScreenTouch and event.pressed and not event.canceled:
		pointer=event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		pointer=event.position
	return pointer.is_finite() and cancel_target(desk).has_point(desk.get_global_transform_with_canvas().affine_inverse()*pointer)


static func display_stop(stops: Array,i: int,campaign: bool) -> Array:
	if i==0 and campaign:
		return [stops[0][0],"Start story","BRAZOS BONEYARD","Four survivors","The convoy is gone. The yard is your only shelter.","Begin Dead Man's Throttle."]
	return stops[i]
