extends RefCounted

# One set of live targets for the glass and the enlarged page. A click between
# two redraws must never act on a different item or an old page's actions.
const PadKeys := {"Enter":"A","H":"A","J":"A","R":"L3","Tab":"B","X":"X","Z":"R3","Right":"Right","Left":"Left"}
const Layout = preload("res://gameplay/thumbs_portrait_layout.gd")
var revision := -1
var frame := Vector2.ZERO
var window := Vector2i.ZERO
var vitals := Vector2i.ZERO
var on_controller := false
var high_contrast := false
var idle := 0.


# Keep the existing draw commands between inputs. The tube shader still runs
# each visible frame. Refresh background changes such as yard power at 5 Hz.
func needs_redraw(screen, delta: float) -> bool:
	var game = screen.game
	if not screen.base and game.wrist.up():
		return not screen.spots.is_empty()
	idle += delta
	if screen.spots.is_empty() or idle>=.2 or revision!=game.pad.revision:
		return true
	if frame!=screen.size or window!=screen.get_window().size:
		return true
	return vitals!=Vector2i(game.hp,game.ap) or on_controller!=game.pad.controller or high_contrast!=game.wrist.high_contrast()


func click(screen, button: int, point: Vector2) -> int:
	var pad = screen.game.pad
	if button==MOUSE_BUTTON_WHEEL_UP:
		return KEY_UP
	if button==MOUSE_BUTTON_WHEEL_DOWN:
		return KEY_DOWN
	if button!=MOUSE_BUTTON_LEFT or not point.is_finite() or revision!=pad.revision or frame!=screen.size:
		return KEY_NONE
	for spot in screen.spots:
		if not spot.rect.has_point(point):
			continue
		if spot.has("tab"):
			pad.change_tab(spot.tab)
		elif spot.has("key"):
			return OS.find_keycode_from_string(spot.key)
		elif spot.has("row"):
			if not Front.touch and spot.row==pad.cursor:
				return KEY_ENTER
			pad.select_row(spot.row)
		break
	return KEY_NONE


# Canvas stretch maps logical controls to actual pixels. Leave the existing
# UP/DOWN/SELECT/CLOSE rail clear even in a very short landscape window.
func paint(screen, page: Dictionary) -> void:
	var game = screen.game
	var worn: bool = screen.base>0
	var touch := Front.touch
	var contrast: bool = game.wrist.high_contrast()
	frame = screen.size
	revision = game.pad.revision
	window = screen.get_window().size
	vitals = Vector2i(game.hp,game.ap)
	on_controller = game.pad.controller
	high_contrast = contrast
	idle = 0.
	var unit := 1.
	if not worn:
		var transform: Transform2D = screen.get_viewport().get_screen_transform()*screen.get_global_transform_with_canvas()
		unit = minf(minf(frame.x,frame.y)/320.,maxf(1.,1./maxf(.01,transform.y.length())))
	elif touch:
		unit = glass_unit(game.wrist)
	var portrait := not worn and frame.y>frame.x
	var edge := 8.*unit
	var bounds := Rect2(Vector2.ZERO,frame)
	screen.draw_rect(bounds,Color.BLACK if contrast else Color("0f0a03f2"))
	if not contrast:
		for y in range(0,int(frame.y),4):
			screen.draw_rect(Rect2(0,y,frame.x,1),Color("00000038"))
	var box := bounds.grow(-edge)
	if touch and not worn:
		box.size.x -= 60.*Layout.unit(frame) if portrait else 128.*frame.y/720.
	if worn:
		box = bounds.grow(-24.)
	else:
		var maximum := Vector2(1080,620)*maxf(unit,minf(frame.x/1280.,frame.y/720.))
		if not portrait and box.size.x>maximum.x:
			box.position.x += (box.size.x-maximum.x)*.5
			box.size.x = maximum.x
		if not portrait and box.size.y>maximum.y:
			box.position.y += (box.size.y-maximum.y)*.5
			box.size.y = maximum.y
	var normal := (25. if touch else 21.)*minf(frame.x/1280.,frame.y/720.)
	screen.small = screen.base if worn else roundi(maxf(15.*unit,normal))
	var previous: float = screen.dim
	var previous_stroke: float = screen.stroke
	# A two-unit outline can disappear when a 1280 canvas is shown at 320 px.
	screen.stroke = 2. if worn else maxf(2.,ceilf(unit))
	screen.dim = 1. if contrast else .78
	# The tube has a fixed text resolution. Only the hit targets need to grow
	# as the window gets shorter. Preserve room for two rows and the item state.
	var spacing := 1. if worn else unit
	var top := header(screen,box,spacing)
	var bottom := footer(screen,box,page,portrait,unit)
	var body := Rect2(box.position.x,top,box.size.x,bottom-top)
	var gap := maxf(18.,8.*unit)
	var tall: float = maxf(screen.small+13.,44.*unit+3.) if touch else screen.small+13.
	if game.pad.tab in [3,4,5]:
		tall = maxf(tall,screen.small*2.2+3.)
	var list := body
	var detail := body
	if portrait:
		list.size.x -= 14.
		list.size.y = minf(body.size.y*.5,tall*page.rows.size())
		detail.position.y += list.size.y+gap
		detail.size.y -= list.size.y+gap
	else:
		list.size.x = (body.size.x-gap)*.48
		detail.position.x += list.size.x+gap
		detail.size.x -= list.size.x+gap
	screen.draw_rows(list,page.rows,game.pad.cursor,-1,tall,row_label)
	draw_facts(screen,detail,page.detail,spacing)
	screen.dim = previous
	screen.stroke = previous_stroke


# Convert a finger target from window pixels to tube units at the seated pose.
# Keep a margin for the radial curve and the small roll of the forearm.
static func glass_unit(wrist) -> float:
	var viewport: Viewport = wrist.get_viewport()
	var height := (viewport.get_screen_transform()*viewport.get_visible_rect()).size.y
	var projected: float = height*wrist.GLASS.y/(2.*absf(wrist.RAISED.z)*tan(deg_to_rad(Viewmodel.LENS*.5)))
	return clampf(1.15*wrist.PAGE.y/maxf(1.,projected),1.,1.85)


# A long quest title or a wide setting value can use a second line without
# changing the hit target or cutting off the selected text.
func row_label(screen, strip: Rect2, row: Dictionary, fade: float) -> void:
	var edge := 24. if row.mark else 12.
	var width := strip.size.x-edge-10.
	var x := strip.position.x+edge
	var title: String = row.text
	var value: String = row.value
	var points := fit(title+("  "+value if value else ""),width,screen.small)
	var y := strip.get_center().y
	if points<screen.small*.86 and strip.size.y>=screen.small*1.85:
		var line := floori(strip.size.y*.4)
		if value.is_empty():
			var split := title.rfind(" ",roundi(title.length()*.5))
			if split>0:
				value = title.substr(split+1)
				title = title.left(split)
		if value:
			points = mini(screen.small,line)
			points = mini(fit(title,width,points),fit(value,width,points))
			var at := Vector2(x,y+points*.34)
			HudArt.write(screen,at-Vector2(0,line*.56),title,points,fade)
			HudArt.write(screen,at+Vector2(0,line*.56),value,points,fade,width,HORIZONTAL_ALIGNMENT_RIGHT if row.value else HORIZONTAL_ALIGNMENT_LEFT)
			return
	var base := Vector2(x,y+points*.34)
	HudArt.write(screen,base,title,points,fade)
	HudArt.write(screen,base,value,points,fade,width,HORIZONTAL_ALIGNMENT_RIGHT)


func header(screen, box: Rect2, unit: float) -> float:
	var game = screen.game
	var pad = game.pad
	var title: String = pad.TABS[pad.tab].to_upper()
	var stats := "LV %d   HP %d/%d   AP %d   %d caps" % [game.progress.level(),game.hp,game.progress.max_hp(),game.ap,game.bag.count("caps")]
	if box.size.x<420.*unit:
		stats = "HP %d  AP %d" % [game.hp,game.ap]
	var points := fit(title+"   "+stats,box.size.x,screen.small)
	var at := box.position+Vector2(0,points)
	HudArt.write(screen,at,title,points)
	HudArt.write(screen,at,stats,points,1.,box.size.x,HORIZONTAL_ALIGNMENT_RIGHT)
	var line := at.y+7.*unit
	HudArt.line(screen,Rect2(box.position.x,line,box.size.x,screen.stroke))
	return line+7.*unit


func footer(screen, box: Rect2, page: Dictionary, portrait: bool, unit: float) -> float:
	var pad = screen.game.pad
	var joy: bool = pad.controller and not Front.touch
	var actions: Array = page.keys.duplicate()
	if screen.game.wrist.ready_to_show():
		actions.append(["Z","Wrist" if screen.game.wrist.enlarged else "Enlarge"])
	actions.append(["Tab","Close"])
	var tabs := []
	for i in pad.TABS.size():
		tabs.append([i,pad.TABS[i]])
	var y := tiles(screen,box,tabs,3 if portrait else tabs.size(),unit,true)
	var area := box
	area.end.y = y
	# With pending loot, Resources gains Scrap all. Keep room for two items
	# on a short portrait screen instead of dedicating a third row to Close.
	var columns := 3 if Front.touch and actions.size()>4 else 2
	y = tiles(screen,area,actions,columns if portrait else actions.size(),unit,false)
	var count := "%d / %d" % [pad.cursor+1,page.rows.size()]
	var help := "LB / RB   Tabs" if joy else ("Q / E   Tabs" if not Front.touch else "Tap a row to select")
	var message: String = pad.receipt if pad.receipt else help
	var points := fit(message+"   "+count,box.size.x,roundi(screen.small*.94))
	var margin := 6. if screen.base else 6.*unit
	var at := Vector2(box.position.x,y-margin)
	HudArt.write(screen,at,message,points,1. if pad.receipt else screen.dim)
	HudArt.write(screen,at,count,points,screen.dim,box.size.x,HORIZONTAL_ALIGNMENT_RIGHT)
	return at.y-screen.small-margin


# Allocate by measured label width instead of growing targets into neighbours.
func tiles(screen, box: Rect2, entries: Array, columns: int, unit: float, tabs: bool) -> float:
	var pad = screen.game.pad
	var gap := 5. if screen.base else 5.*unit
	var height: float = maxf(44.*unit,screen.small+18.) if Front.touch else screen.small+14.
	var rows := ceili(float(entries.size())/columns)
	var top := box.end.y-rows*(height+gap)+gap
	for row in rows:
		var first := row*columns
		var words := []
		var total := 0.
		for i in range(first,mini(entries.size(),first+columns)):
			var entry: Array = entries[i]
			var text: String = entry[1]
			if not tabs and not Front.touch:
				var shortcut: String = PadKeys.get(entry[0],entry[0]) if pad.controller else entry[0]
				text = shortcut+" "+text
			var width := HudArt.font().get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,screen.small).x
			total += width
			words.append([text,width])
		var x := box.position.x
		var available := box.size.x-(words.size()-1)*gap
		var minimum := minf(44.*unit,available/words.size())
		for j in words.size():
			var width: float = minimum+(available-minimum*words.size())*words[j][1]/maxf(total,1.)
			var cell := Rect2(x,top+row*(height+gap),width,height)
			var id: Variant = entries[first+j][0]
			var selected: bool = tabs and id==pad.tab
			if selected:
				screen.draw_rect(cell,Color(HudArt.INK,.22))
			screen.box_line(cell,1. if selected else .52)
			var points := fit(words[j][0],width-6.*unit,screen.small)
			HudArt.write(screen,Vector2(x,cell.get_center().y+points*.35),words[j][0],points,1.,width,HORIZONTAL_ALIGNMENT_CENTER)
			screen.spots.append({"rect":cell,"tab":id} if tabs else {"rect":cell,"key":id})
			x += width+gap
	return top-gap


static func fit(text: String, width: float, points: int) -> int:
	var face := HudArt.font()
	var span := face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x
	while points>1 and span>width:
		points = maxi(1,mini(points-1,floori(points*width/span)))
		span = face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x
	return points


# Preserve the amber readout and flag, fitting dense resource or site facts
# within the card before the action row. Long descriptions use remaining lines.
func draw_facts(screen, box: Rect2, detail: Dictionary, unit: float) -> void:
	var points: int = screen.small
	var y := box.position.y
	if detail.has("flag"):
		var high := minf(points*2.8,box.size.y*.22)
		screen.draw_texture_rect(detail.flag,Rect2(box.position,Vector2(high*1.5,high)),false)
		var left := high*1.5+8.
		for word in [detail.title,detail.owner]:
			var label := fit(word,box.size.x-left,mini(points,floori(high*.43)))
			HudArt.write(screen,Vector2(box.position.x+left,y+label),word,label)
			y += high*.5
		y += 6.
	if detail.has("lead"):
		y = screen.paragraph(Vector2(box.position.x,y),detail.lead,box.size.x,1,box.end.y)+points
	var count: int = detail.stats.size()
	var columns := 2 if count>=4 else 1
	var gap := maxf(6.*unit,points*.55)
	var width := (box.size.x-gap*(columns-1))/columns
	var height := minf(points+12.*unit,(box.end.y-y)/maxi(1,ceili(float(count)/columns)))
	for i in count:
		var stat: Array = detail.stats[i]
		var cell := Rect2(box.position.x+(i%columns)*(width+gap),y+floori(float(i)/columns)*height,width,height)
		if i==count-1 and count%columns:
			cell.size.x = box.size.x
		var label := fit(stat[0]+"  "+stat[1],cell.size.x-6.,mini(points,floori(height*.7)))
		var fade: float = screen.dim if stat.size()>2 and stat[2]==2 else 1.
		screen.bracket(cell,label*.85)
		var at := cell.position+Vector2(0,height*.5+label*.34)
		HudArt.write(screen,at,stat[0],label,fade)
		HudArt.write(screen,at,stat[1],label,fade,cell.size.x-6.,HORIZONTAL_ALIGNMENT_RIGHT)
	y += height*ceili(float(count)/columns)
	screen.paragraph(Vector2(box.position.x,y+4.),detail.text,box.size.x,1.,box.end.y)
