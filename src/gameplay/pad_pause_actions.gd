extends RefCounted
# Existing pause actions use nonoverlapping touch cells.
# A single row-major order keeps the original key and text paired.
static func paint(screen,box: Rect2,actions: Array) -> float:
	var gap := 6.0
	var columns := 3 if box.size.x<480 else 5
	var width := (box.size.x-gap*(columns-1))/columns
	var high := maxf(44.,screen.small+20.)
	var rows := ceili(float(actions.size())/columns)
	var top := box.end.y-rows*high-(rows-1)*gap
	for i in actions.size():
		var rect := Rect2(box.position.x+(i%columns)*(width+gap),top+floori(float(i)/columns)*(high+gap),width,high)
		screen.draw_rect(rect,Color(HudArt.INK,.07))
		screen.box_line(rect,.45)
		HudArt.write(screen,Vector2(rect.position.x,rect.get_center().y+screen.small*.35),actions[i][1],screen.small,1.,width,HORIZONTAL_ALIGNMENT_CENTER)
		screen.spots.append({"rect":rect,"key":actions[i][0]})
	return top-8.
