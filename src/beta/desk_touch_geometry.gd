extends RefCounted

# Keep the original desktop layout and accepted narrow landscape exact.
# Portrait phones use local density-independent units for readable travel targets.
const MARGIN := 4.0
const FOOTER := 44.0

static func portrait(size: Vector2) -> bool:
	return size.x>=270.0 and size.y>size.x and size.y>=360.0


static func compact(size: Vector2) -> bool:
	return portrait(size) or (size.x>=480.0 and size.x>=size.y and size.y>=270.0 and size.y<=480.0)


static func portrait_layout(size: Vector2) -> Dictionary:
	var header_h := 44.0 if size.y>=420.0 else 32.0
	var footer_h := 48.0 if size.y>=420.0 else FOOTER
	var top := MARGIN*2.0+header_h
	var footer_y := size.y-MARGIN-footer_h
	var available := footer_y-MARGIN-top
	var gap := MARGIN if available>=6.0*44.0+5.0*MARGIN else 0.0
	var row_h := minf(48.0,floorf((available-5.0*gap)/6.0))
	var rows: Array[Rect2] = []
	for i in 6:
		rows.append(Rect2(MARGIN,top+(row_h+gap)*i,size.x-MARGIN*2.0,row_h))
	var half := floorf((size.x-MARGIN*3.0)*.5)
	var info_top := rows[-1].end.y+MARGIN
	return {"rows":rows,
		"header":Rect2(MARGIN,MARGIN,size.x-MARGIN*2.0,header_h),
		"resume":Rect2(MARGIN,footer_y,half,footer_h),
		"quit_running":Rect2(MARGIN*2.0+half,footer_y,size.x-MARGIN*3.0-half,footer_h),
		"quit_initial":Rect2(MARGIN,footer_y,size.x-MARGIN*2.0,footer_h),
		"right":Rect2(MARGIN,info_top,size.x-MARGIN*2.0,maxf(0.0,footer_y-MARGIN-info_top)),
		"row_height":row_h}


static func layout(size: Vector2) -> Dictionary:
	if portrait(size):
		return portrait_layout(size)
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
# may remain 1280x720 even when the real window is 640x360. Sizes and scale
# are returned in Handset units, which are window pixels except on a phone.
static func window_metrics(control: Control) -> Dictionary:
	var window := control.get_window()
	var pixels := Vector2(DisplayServer.window_get_size(window.get_window_id()))
	# Headless DisplayServer has no physical window (Godot returns zero).
	# Only an explicit native QA simulation may use the live logical Window size.
	if DisplayServer.get_name()=="headless" and OS.get_environment("LONESTAR_NATIVE_DESK_LOGICAL_WINDOW")=="1":
		pixels = Vector2(window.size)
	# Documented chain from CanvasItem-local to containing-window pixels.
	var screen: Transform2D = control.get_viewport().get_screen_transform()*control.get_global_transform_with_canvas()
	var scale := Vector2(screen.x.length(),screen.y.length())
	var coverage := control.size*scale
	var error := (coverage-pixels).abs()
	var valid := scale.x>0.0 and scale.y>0.0 and screen.x.x>0.0 and screen.y.y>0.0 and absf(screen.x.y)<.0001 and absf(screen.y.x)<.0001 and error.x<=1.0 and error.y<=1.0
	var density := Handset.density(window)
	pixels /= density
	scale /= density
	return {"pixels":pixels,"scale":scale,"coverage":coverage,"error":error,"valid":valid,
		"compact":valid and compact(pixels)}


static func pointer_row(control:Control, viewport_point:Vector2, running:bool) -> int:
	var frame := window_metrics(control)
	if not frame.compact:
		return -10
	var local:Vector2 = control.get_global_transform_with_canvas().affine_inverse()*viewport_point
	return hit(frame.pixels,local*frame.scale,running)
