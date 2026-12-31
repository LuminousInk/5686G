class_name PadScreen
extends PadInk
const JOY := {JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,
	JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_X,JOY_BUTTON_Y:KEY_H,JOY_BUTTON_LEFT_SHOULDER:KEY_Q,
	JOY_BUTTON_RIGHT_SHOULDER:KEY_E,JOY_BUTTON_BACK:KEY_TAB,JOY_BUTTON_START:KEY_ESCAPE}
var game
var kind := ""
var cursor := 0
var pane := 0
var base := 0
var hush := 0.0
var said := ""
var parting := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func covers() -> bool:
	return kind not in ["","talk"]

func current() -> String:
	if game.shell and game.shell.opened():
		return ""
	if game.front and game.front.state:
		return "front"
	if game.corridor and game.corridor.atlas.visible:
		return ""
	if get_tree().paused:
		return "" if get_node("/root/LimboConsole").is_open() else "pause"
	if game.pad.tab>=0:
		return "pad"
	for desk in [game.car.bay,game.plots.desk]:
		if desk.screen:
			return desk.screen
	if game.armory.active:
		return "bench"
	if game.ticket.shopping and not game.conversation.active:
		return "shop"
	return "talk" if game.modal else ""


func _process(delta: float) -> void:
	var next := current()
	# Words wait for the view to come round, ease in, and fade out after the last one.
	hush = maxf(0,hush-delta)
	parting = maxf(0,parting-delta)
	modulate.a = 1-smoothstep(0,.24,hush) if kind=="talk" else 1.0
	if next!=kind:
		parting = .22 if kind=="talk" and next.is_empty() else 0.0
		cursor = 0
		pane = 1
		kind = next
		if kind=="talk":
			hush = .42
			modulate.a = 0
		queue_redraw()
	elif kind or parting>0 or said:
		queue_redraw()
	said = game.modal if kind=="talk" else (said if parting>0 else "")
	if parting>0:
		modulate.a = parting/.22
	game.hud.art.visible = not covers() and game.wrist.lift<.3 and not (game.shell and game.shell.opened())


# Gamepad and mouse become the keys each screen already understands.
func translate(event: InputEvent) -> InputEvent:
	kind = current()
	var code := 0
	if event is InputEventJoypadButton and event.pressed:
		code = JOY.get(event.button_index,0)
		if kind.is_empty() and not game.overview.visible and code!=KEY_TAB and event.button_index!=JOY_BUTTON_START:
			return event
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and kind:
		var worn: bool = kind=="pad" and game.wrist.up()
		var point: Vector2 = game.wrist.touch(event.position) if worn else event.position
		for spot in (game.wrist.page.spots if worn else spots):
			if spot.rect.has_point(point):
				code = press(spot)
	elif event is InputEventKey and event.pressed and not event.echo:
		code = event.physical_keycode
	if code==0:
		return event
	code = steer(code)
	if event is InputEventKey and code==event.physical_keycode:
		return event
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.keycode = code
	key.pressed = true
	return key


func press(spot: Dictionary) -> int:
	if spot.has("tab"):
		game.pad.cursor = 0
		game.pad.open(spot.tab)
		return KEY_NONE
	if spot.has("key"):
		return KEY_ESCAPE if spot.key=="Esc" else OS.find_keycode_from_string(spot.key)
	var same: bool = spot.row==at() and spot.get("pane",pane)==pane
	pane = spot.get("pane",pane)
	if kind=="pad":
		game.pad.cursor = spot.row
	elif kind in ["mounts","trunk","plot"]:
		(game.plots.desk if kind=="plot" else game.car.bay).cursor = spot.row
	else:
		cursor = spot.row
	return KEY_ENTER if same or (Front.touch and kind=="talk") else KEY_NONE


# Numbered screens gain a cursor; their number keys keep working.
func steer(code: int) -> int:
	if kind not in ["talk","shop","bench"]:
		return code
	var total: int = {"talk":choices().size(),"shop":game.ticket.GOODS.size(),"bench":game.armory.MODS.size()}[kind]
	match code:
		KEY_UP,KEY_W: cursor = posmod(cursor-1,maxi(1,total))
		KEY_DOWN,KEY_S: cursor = posmod(cursor+1,maxi(1,total))
		KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D: pane = 1-pane
		KEY_ENTER,KEY_KP_ENTER,KEY_E:
			return KEY_1+(cursor*2+(0 if pane==1 else 1) if kind=="shop" else mini(cursor,maxi(0,total-1)))
	return code


func flat_touch_portrait() -> bool:
	return base==0 and kind=="pad" and Front.touch and size.x>0 and size.y>size.x


func narrow() -> bool:
	return base==0 and (size.x<=760 or flat_touch_portrait())


func at() -> int:
	return {"pad":game.pad,"plot":game.plots.desk,"mounts":game.car.bay,"trunk":game.car.bay}.get(kind,self).cursor


func choices() -> PackedStringArray:
	var found := PackedStringArray()
	for line in (said if parting>0 else game.modal).split("\n"):
		if line.length()>3 and line[0].is_valid_int() and line.substr(1,2)=="  ":
			found.append(line.substr(1).strip_edges())
	return found


func _draw() -> void:
	spots.clear()
	if (kind.is_empty() and parting<=0) or kind=="front" or (kind=="pad" and not base and game.wrist.up()):
		return
	var compact := narrow()
	small = base if base else (14 if compact else (roundi((26 if Front.touch else 21)*maxf(1,size.y/720)) if size.y>=700 else 17))
	if flat_touch_portrait():
		small = roundi(16.*maxf(1.,size.x/390.))
	if kind=="talk" or parting>0:
		draw_talk()
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("0f0a03f2"))
	for y in range(0,int(size.y),4):
		draw_rect(Rect2(0,y,size.x,1),Color("00000038"))
	var wide := minf(1080*maxf(1,size.y/720),size.x-(28 if compact else (56 if base else 100)))
	var high := minf(620*maxf(1,size.y/720),size.y-(28 if compact else (64 if base else 80)))
	var inner := Rect2(((size-Vector2(wide,high))*.5).floor(),Vector2(wide,high))
	if flat_touch_portrait():
		# Thumbs owns the right rail: UP/DOWN/SELECT/CLOSE must not cover page targets.
		var reserve:float=60.*preload("res://gameplay/thumbs_portrait_layout.gd").unit(size)
		inner = Rect2(Vector2(14.,inner.position.y),Vector2(size.x-28.-reserve,high))
	var page := PadPages.build(game,kind,at())
	var top := header(inner,page)
	var bottom := footer(inner,page)
	var body := Rect2(inner.position.x,top,inner.size.x,bottom-top)
	if page.has("split"):
		draw_split(body,page)
	elif page.get("plain",false):
		draw_rows(Rect2(body.position,Vector2(minf(560,body.size.x),body.size.y)),page.rows,-1)
	elif compact:
		var share := minf(body.size.y*.52,page.rows.size()*(small+13.0))
		draw_rows(Rect2(body.position,Vector2(body.size.x-14,share)),page.rows,at())
		var detail_box := Rect2(body.position+Vector2(0,share+16),body.size-Vector2(0,share+16))
		if not _compact_standing_plot(detail_box,page.detail):
			draw_detail(detail_box,page.detail)
	else:
		var split := .5 if base else .44
		var gap := .045 if base else .08
		draw_rows(Rect2(body.position,Vector2(body.size.x*split,body.size.y)),page.rows,at())
		draw_detail(Rect2(body.position+Vector2(body.size.x*(split+gap),0),Vector2(body.size.x*(1-split-gap),body.size.y)),page.detail)


# Title and condition run along one ruled line.
func header(box: Rect2, page: Dictionary) -> float:
	var stats = game.progress
	var title: String = page.get("title","ITEMS" if game.pad.tab<2 else "SETTINGS" if game.pad.tab==4 else "DATA")
	var big := small+7
	var start := HudArt.font().get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,big).x+22
	var facts := [["LVL",str(stats.level())],["HP","%d/%d" % [game.hp,stats.max_hp()]],["AP","%d/100" % game.ap],["Caps",str(game.bag.count("caps"))]]
	if narrow():
		facts = [["HP",str(game.hp)],["Caps",str(game.bag.count("caps"))]]
	var y := box.position.y+10
	HudArt.line(self,Rect2(box.position.x,y,8,2))
	HudArt.line(self,Rect2(box.position.x,y,2,14))
	HudArt.write(self,Vector2(box.position.x+14,y+big*.36),title,big)
	# Each cell is as wide as its own words need.
	var letters := 0
	for fact in facts:
		letters += (fact[0]+fact[1]).length()+2
	var x := box.position.x+start
	for i in facts.size():
		var each: float = (box.size.x-start)*((facts[i][0]+facts[i][1]).length()+2)/letters
		var cell := Rect2(x,y,each-(8 if i<facts.size()-1 else 0),small+14)
		x += each
		bracket(cell,small+8.0)
		HudArt.write(self,cell.position+Vector2(6,small+6),facts[i][0],small)
		HudArt.write(self,cell.position+Vector2(0,small+6),facts[i][1],small,1,cell.size.x-10,HORIZONTAL_ALIGNMENT_RIGHT)
	return y+small+34


# Tabs sit on the bottom rule; the open one is boxed.
func footer(box: Rect2, page: Dictionary) -> float:
	if flat_touch_portrait():return portrait_pad_footer(box,page)
	if Front.touch and kind in ["mounts","trunk"]:return preload("res://vehicles/vehicle_touch_actions.gd").paint(self,box,page.keys)
	if Front.touch and kind=="pause":return preload("res://gameplay/pad_pause_actions.gd").paint(self,box,page.keys)
	var y := box.end.y-small-4
	if kind=="pad":
		var letters: int = "".join(game.pad.TABS).length()+game.pad.TABS.size()*2
		var x := box.position.x
		for i in game.pad.TABS.size():
			var each: float = box.size.x*(game.pad.TABS[i].length()+2)/letters
			var word := HudArt.font().get_string_size(game.pad.TABS[i],HORIZONTAL_ALIGNMENT_LEFT,-1,small).x+(14 if narrow() else 28)
			var tab := Rect2(roundf(x+(each-word)*.5),y-small*.5-7,roundf(word),small+14)
			HudArt.line(self,Rect2(x,y,tab.position.x-x,2))
			HudArt.line(self,Rect2(tab.end.x,y,x+each-tab.end.x,2))
			HudArt.write(self,Vector2(tab.position.x,y+small*.36),game.pad.TABS[i],small,1,tab.size.x,HORIZONTAL_ALIGNMENT_CENTER)
			# Retain the larger touch target within its own allocated tab cell.
			var hit_cell := Rect2(x,tab.position.y-4,each,tab.size.y+8)
			spots.append({"rect":tab.grow(4).intersection(hit_cell),"tab":i})
			if i==game.pad.tab:
				draw_rect(tab,Color(HudArt.INK,.16))
				box_line(tab)
			x += each
		for edge in [box.position.x,box.end.x-2]:
			HudArt.line(self,Rect2(edge,y-10,2,12))
	else:
		HudArt.line(self,Rect2(box.position.x,y,box.size.x,2))
		for edge in [box.position.x,box.end.x-2]:
			HudArt.line(self,Rect2(edge,y-10,2,12))
	# Actions line up at the right, above the rule.
	var actions: Array = page.keys.duplicate()
	if kind=="pad":
		actions.append(["Tab","Close"])
	# Keep the action hit rectangles separated from the enlarged tab hit rectangles.
	var row := y-small-10-(6 if kind=="pad" else 0)
	var x := box.end.x
	for i in range(actions.size()-1,-1,-1):
		var text: String = actions[i][1] if Front.touch else "%s) %s" % actions[i]
		var word := HudArt.font().get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,small).x
		if x-word<box.position.x:
			x = box.end.x
			row -= small+8
		x -= word
		HudArt.write(self,Vector2(x,row),text,small)
		spots.append({"rect":Rect2(x-4,row-small,word+8,small+8).grow(12 if Front.touch else 0),"key":actions[i][0]})
		x -= 44 if Front.touch else 24
	return row-small-12


func draw_split(box: Rect2, page: Dictionary) -> void:
	var half := box.size.x*.5-(8 if narrow() else 30)
	for side in 2:
		var x := box.position.x+side*(box.size.x-half)
		HudArt.write(self,Vector2(x,box.position.y+small),page.heads[side],small,1.0 if side==pane else dim,half)
		var list := Rect2(x,box.position.y+small+14,half,page.split[side].size()*(small+13.0))
		draw_rows(list,page.split[side],cursor if side==pane else -1,side)
	var low: float = box.position.y+small+34+page.split[0].size()*(small+13.0)
	paragraph(Vector2(box.position.x,low),page.note,box.size.x,1,box.end.y)


# In phone portrait the flat PAD is a separate responsive view, not the
# wearable's fixed base=24 page. Keep each existing action/tab and its own
# touch rectangle; two rows of tabs avoid microscopic or overlapping labels.
func portrait_pad_footer(box:Rect2,page:Dictionary)->float:
	var phone_unit:float=maxf(1.,size.x/320.)
	var gap:float=4.*phone_unit
	var h:float=46.*phone_unit
	var tabs:int=game.pad.TABS.size()
	var tab_columns:int=3
	var tab_rows:int=ceili(float(tabs)/float(tab_columns))
	var tab_top:float=box.end.y-tab_rows*h-(tab_rows-1)*gap
	var tab_w:float=(box.size.x-(tab_columns-1)*gap)/float(tab_columns)
	for i:int in range(tabs):
		var tile:=Rect2(Vector2(box.position.x+(i%tab_columns)*(tab_w+gap),tab_top+floori(float(i)/tab_columns)*(h+gap)),Vector2(tab_w,h))
		var label:String=game.pad.TABS[i]
		var width:float=HudArt.font().get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,small).x
		var font_size:int=maxi(1,mini(small,floori(small*(tile.size.x-12.*phone_unit)/maxf(1.,width))))
		if i==game.pad.tab:draw_rect(tile,Color(HudArt.INK,.16))
		box_line(tile)
		HudArt.write(self,tile.position+Vector2(0.,tile.size.y*.5+font_size*.36),label,font_size,1,tile.size.x,HORIZONTAL_ALIGNMENT_CENTER)
		spots.append({"rect":tile,"tab":i})
	var actions:Array=page.keys.duplicate()
	actions.append(["Tab","Close"])
	var columns:int=2
	var count:int=ceili(float(actions.size())/float(columns))
	var top:float=tab_top-gap-count*h-(count-1)*gap
	var action_w:float=(box.size.x-gap)/float(columns)
	for i:int in range(actions.size()):
		var tile:=Rect2(Vector2(box.position.x+(i%columns)*(action_w+gap),top+floori(float(i)/columns)*(h+gap)),Vector2(action_w,h))
		var label:String=actions[i][1]
		var width:float=HudArt.font().get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,small).x
		var font_size:int=maxi(1,mini(small,floori(small*(tile.size.x-12.*phone_unit)/maxf(1.,width))))
		box_line(tile)
		HudArt.write(self,tile.position+Vector2(0.,tile.size.y*.5+font_size*.36),label,font_size,1,tile.size.x,HORIZONTAL_ALIGNMENT_CENTER)
		spots.append({"rect":tile,"key":actions[i][0]})
	return top-12.*phone_unit


# Speech stays on the picture: a soft fade, the line, then the replies.
func draw_talk() -> void:
	var options := choices()
	var words: PackedStringArray = (said if parting>0 else game.modal).split("\n")
	var spoken := PackedStringArray()
	for text in words.slice(1):
		if text.strip_edges() and not (text[0].is_valid_int() and text.substr(1,2)=="  "):
			spoken.append(text)
	# Between the two readouts when there is room, above them otherwise.
	var unit := maxf(1,size.y/720)
	var between := size.x>=1240*unit
	var wide := 640*unit if between else minf(720*unit,size.x-28)
	var x := roundf((size.x-wide)*.5)
	var face := HudArt.font()
	var speech := "\n".join(spoken)
	var heights := []
	for option in options:
		heights.append(face.get_multiline_string_size(option,HORIZONTAL_ALIGNMENT_LEFT,wide-34,small).y+10)
	var total: float = (0.0 if options else small*1.4)+face.get_multiline_string_size(speech,HORIZONTAL_ALIGNMENT_CENTER,wide,small).y+small+34+heights.reduce(func(a,b): return a+b,0.0)
	var y := maxf(8,size.y-total-(30*unit if between else (110.0 if not narrow() else 86.0)))
	for i in 24:
		draw_rect(Rect2(0,y-60+i*4,size.x,4),Color("0f0a03",.72*i/24.0))
	draw_rect(Rect2(0,y+36,size.x,size.y-y-36),Color("0f0a03",.72))
	HudArt.write(self,Vector2(x,y+small),StoryWords.title(words[0]),small,1,wide,HORIZONTAL_ALIGNMENT_CENTER)
	y = paragraph(Vector2(x,y+small+8),speech,wide,1,size.y,HORIZONTAL_ALIGNMENT_CENTER)+16
	if options.is_empty() and parting<=0:
		# Nothing to answer. A tap anywhere goes on.
		spots.append({"rect":Rect2(Vector2.ZERO,size),"row":cursor})
		HudArt.write(self,Vector2(x,y+small),"Tap" if Front.touch else "E",roundi(small*.8),.6,wide,HORIZONTAL_ALIGNMENT_CENTER)
	for i in options.size():
		var strip := Rect2(x,y,wide,heights[i]-3)
		if i==cursor:
			draw_rect(strip,Color(HudArt.INK,.16))
			box_line(strip)
		if parting<=0:
			spots.append({"rect":strip,"row":i})
		paragraph(strip.position+Vector2(17,3),options[i],wide-34,1,size.y)
		y += heights[i]


# A built plot can have seven full price/status fields beneath its two rows.
# On a short touch viewport, fit real glyphs in the existing detail rectangle,
# without moving the row or action hit targets and without dropping a price.
func _compact_standing_plot(box: Rect2, detail: Dictionary) -> bool:
	if base!=0 or kind!="plot" or not Front.touch or size.x<480. or size.x>760. or size.y<320. or size.y>429. or size.x<size.y:
		return false
	if not game.plots.sites[game.plots.desk.at].building or not detail.has("flag") or not detail.has("stats"):
		return false
	var face := HudArt.font()
	# Leave any existing standing detail that already fits exactly as it is.
	var original_cell := (box.size.x-14.)*.5
	var narrow_facts := 0
	for stat in detail.stats:
		if face.get_string_size(String(stat[0])+"  "+String(stat[1]),HORIZONTAL_ALIGNMENT_LEFT,-1,small).x+16.<=original_cell:
			narrow_facts += 1
	var original_rows: int = ceili(narrow_facts/2.)+detail.stats.size()-narrow_facts
	if small*3.+10.+original_rows*(small+15.)<=box.size.y:
		return false
	var gap := 8.
	var cell := (box.size.x-gap*2.)/3.
	var points := small
	while points>=12:
		var height := ceilf(face.get_height(points))+8.
		var title: String = detail.title
		var owner: String = detail.owner
		var flag_w := (height-4.)*1.5
		var title_w := face.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x
		var owner_w := face.get_string_size(owner,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x
		var labels: Array[String] = []
		var fits := flag_w+title_w+owner_w+24.<=box.size.x
		for stat in detail.stats:
			var label := (String(stat[0])+"  "+String(stat[1])).strip_edges()
			labels.append(label)
			fits = fits and face.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x+8.<=cell
		var rows := ceili(labels.size()/3.)
		if fits and (rows+1)*height<=box.size.y:
			var y := box.position.y
			var baseline := y+4.+face.get_ascent(points)
			draw_texture_rect(detail.flag,Rect2(box.position+Vector2(0.,2.),Vector2(flag_w,height-4.)),false)
			HudArt.write(self,Vector2(box.position.x+flag_w+8.,baseline),title,points)
			HudArt.write(self,Vector2(box.end.x-owner_w-4.,baseline),owner,points,dim)
			for i in labels.size():
				var x := box.position.x+(i%3)*(cell+gap)
				var top := y+(1+floori(i/3.))*height
				var stat: Array = detail.stats[i]
				var fade: float = dim if stat.size()>2 and stat[2]==2 else 1.
				HudArt.write(self,Vector2(x+4.,top+4.+face.get_ascent(points)),labels[i],points,fade)
			paragraph(box.position+Vector2(0.,(rows+1)*height),detail.text,box.size.x,1,box.end.y)
			return true
		points -= 1
	return false
