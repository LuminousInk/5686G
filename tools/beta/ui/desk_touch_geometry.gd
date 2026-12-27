extends RefCounted

# The owner desk's original 1280x720 layout is unchanged for desktop-sized
# and portrait windows. Use actual local viewport pixels on narrow landscapes.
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
