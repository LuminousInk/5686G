extends RefCounted
# Vehicle bay/trunk only. CanvasItems/expand uses logical drawing coordinates;
# convert an actual measured physical touch size/gap back to local coordinates.
const Geometry=preload("res://beta/desk_touch_geometry.gd")

static func paint(screen,box:Rect2,actions:Array)->float:
	var metrics:Dictionary=Geometry.window_metrics(screen)
	if not metrics.valid:
		# A non-windowed or unreported viewport retains the prior logical page.
		return preload("res://gameplay/pad_pause_actions.gd").paint(screen,box,actions)
	var scale:Vector2=metrics.scale
	var pixels:float=box.size.x*scale.x
	var columns:int=3 if pixels<360. else 4 if pixels<480. else 5
	columns=maxi(1,mini(columns,floori((pixels+6.)/50.)))
	var gap_x:float=6./scale.x
	var gap_y:float=6./scale.y
	var width:float=(box.size.x-gap_x*(columns-1))/columns
	var high:float=maxf(46./scale.y,screen.small+20.)
	var rows:int=ceili(float(actions.size())/columns)
	var top:float=box.end.y-rows*high-(rows-1)*gap_y
	var base_font:int=maxi(screen.small,ceili(14./scale.y))
	for i in actions.size():
		var cell:=Rect2(box.position.x+(i%columns)*(width+gap_x),top+floori(float(i)/columns)*(high+gap_y),width,high)
		var label:String=actions[i][1]
		var word:float=HudArt.font().get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,base_font).x
		var points:int=maxi(1,mini(base_font,floori(base_font*(width-12./scale.x)/maxf(1.,word))))
		screen.draw_rect(cell,Color(HudArt.INK,.07))
		screen.box_line(cell,.45)
		HudArt.write(screen,Vector2(cell.position.x,cell.get_center().y+points*.35),label,points,1.,width,HORIZONTAL_ALIGNMENT_CENTER)
		screen.spots.append({"rect":cell,"key":actions[i][0]})
	return top-8./scale.y
