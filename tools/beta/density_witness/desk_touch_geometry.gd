extends RefCounted

# The owner desk's original 1280x720 layout is unchanged for desktop-sized
# and portrait windows. Use density-independent local units on Android.
# Non-Android uses one layout unit per physical window pixel.
const MARGIN := 4.0
const FOOTER := 44.0

static func compact(size: Vector2) -> bool:
	return size.x>=480.0 and size.x>=size.y and size.y>=270.0 and size.y<=480.0

static func layout(size: Vector2) -> Dictionary:
	var left := floorf(size.x*.5)
	var row_h := floorf((size.y-MARGIN*3.0-FOOTER)/6.0)
	var rows: Array[Rect2] = []
	for i in 6:
		rows.append(Rect2(MARGIN,MARGIN+row_h*i,left-MARGIN*2.0,row_h))
	var y := size.y-MARGIN-FOOTER
	var half := floorf((left-MARGIN*3.0)*.5)
	return {"rows": rows,
		"resume": Rect2(MARGIN,y,half,FOOTER),
		"quit_running": Rect2(MARGIN*2.0+half,y,left-MARGIN*3.0-half,FOOTER),
		"quit_initial": Rect2(MARGIN,y,left-MARGIN*2.0,FOOTER),
		"right": Rect2(left,0,size.x-left,size.y),
		"row_height":row_h}

static func hit(size: Vector2, point:Vector2, running:bool) -> int:
	var g := layout(size)
	for i in 6:
		if g.rows[i].has_point(point):
			return i
	if running and g.resume.has_point(point):
		return -1
	var quit_rect: Rect2 = g.quit_running if running else g.quit_initial
	if quit_rect.has_point(point):
		return -2
	return -10



# Packaged game uses canvas_items/expand, so Control.size is logical and
# may remain 1280x720 even when the real window is 640x360.
static func density_for_android(is_android: bool, dpi: int) -> float:
	return float(dpi)/160.0 if is_android and dpi>0 else 1.0


static func window_metrics(control: Control) -> Dictionary:
	# Runtime source: platform-reported Android density only; no QA override.
	var density := 1.0
	if OS.get_name()=="Android":
		var screen_id := control.get_window().current_screen
		density=density_for_android(true,DisplayServer.screen_get_dpi(screen_id))
	return metrics_for_density(control,density)


# Explicit argument enables isolated QA without changing OS settings or game state.
static func metrics_for_density(control: Control, density: float) -> Dictionary:
	var window := control.get_window()
	var pixels := Vector2(DisplayServer.window_get_size(window.get_window_id()))
	# Documented chain from CanvasItem-local to containing-window pixels.
	var screen: Transform2D = control.get_viewport().get_screen_transform()*control.get_global_transform_with_canvas()
	var scale := Vector2(screen.x.length(),screen.y.length())
	var coverage := control.size*scale
	var error := (coverage-pixels).abs()
	var valid := scale.x>0.0 and scale.y>0.0 and screen.x.x>0.0 and screen.y.y>0.0 and absf(screen.x.y)<.0001 and absf(screen.y.x)<.0001 and error.x<=1.0 and error.y<=1.0
	var units := pixels/density if density>0.0 else pixels
	var layout_scale := scale/density if density>0.0 else scale
	return {"pixels":pixels,"units":units,"density":density,"scale":scale,"layout_scale":layout_scale,
		"coverage":coverage,"error":error,"valid":valid and density>0.0,
		"compact":valid and density>0.0 and compact(units)}


static func pointer_row(control:Control, viewport_point:Vector2, running:bool) -> int:
	return pointer_row_for_metrics(control,viewport_point,running,window_metrics(control))


static func pointer_row_for_metrics(control:Control, viewport_point:Vector2, running:bool, frame:Dictionary) -> int:
	if not frame.compact:
		return -10
	var local:Vector2 = control.get_global_transform_with_canvas().affine_inverse()*viewport_point
	return hit(frame.units,local*frame.layout_scale,running)
