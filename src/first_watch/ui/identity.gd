extends RefCounted

# Identity and class share the same live actor and draft. Selection remains
# provisional until Review signs it through the ordinary manifest action.
const JOBS := ConvoyState.JOBS
const CLASS_ORDER := ["job0","job1","job2","job3","job4","back","next"]


# Authored panels shrink with the viewport. A compact panel already draws
# in physical pixels, so use a 1x glyph atlas even on a narrow phone.
static func mobile_text(panel, r: Rect2, words: String, font: Font, px: int, color: Color, align: int, shade: bool) -> void:
	if r.size.x<=0. or words.is_empty():
		return
	# The narrowest selector can fit a long value in the existing body face
	# without clipping the last letters or shrinking below 12 px.
	if font==panel.CRT and panel.type_size(font,words,12).x>r.size.x:
		font = panel.BODY
	# Even a fractional overflow drops an entire final glyph (e.g. the N
	# in SIGN beside the indicator lamp at 320 px).
	while px>12 and panel.type_size(font,words,px).x>floorf(r.size.x):
		px -= 1
	var at := Vector2(r.position.x,r.get_center().y+(font.get_ascent(px)-font.get_descent(px))*.5).round()
	var flags := TextServer.JUSTIFICATION_WORD_BOUND | TextServer.JUSTIFICATION_KASHIDA
	if shade:
		panel.draw_string(font,at+Vector2.DOWN*2,words,align,r.size.x,px,Color("080604df"),flags,
			TextServer.DIRECTION_AUTO,TextServer.ORIENTATION_HORIZONTAL,1.)
	panel.draw_string(font,at,words,align,r.size.x,px,color,flags,
		TextServer.DIRECTION_AUTO,TextServer.ORIENTATION_HORIZONTAL,1.)


static func hint(panel, rect: Rect2) -> void:
	var help: String = panel.way("Drag to turn","Drag to turn      Z   View","Y   Turn      X   View")
	panel.ink(rect,help,panel.BODY,21,panel.dim,2)


static func navigate(panel, code: int) -> bool:
	if panel.using_pad and code==KEY_Y:
		panel.activate("turn_right")
		return true
	if panel.page==1:
		# Enter must not silently advance with a different highlighted class.
		if code in [KEY_ENTER,KEY_KP_ENTER] and panel.cursor.begins_with("job") and panel.cursor!="job%d"%panel.draft.job:
			panel.activate(panel.cursor)
			return true
		if not panel.compact_layout:
			return false
		return _browse_class(panel,code)
	if not panel.compact_layout:
		return false
	var field: String = panel.cursor.trim_prefix("+").trim_prefix("-")
	var order: Array = ["name"] + panel.FIELDS + ["back","next"]
	var index := order.find(field)
	if code in [KEY_UP,KEY_W,KEY_DOWN,KEY_S,KEY_TAB]:
		var step := -1 if code in [KEY_UP,KEY_W] else 1
		index = order.find("body") if index<0 else posmod(index+step,order.size())
		panel.select(order[index],true)
	elif index>=0 and index<=panel.FIELDS.size() and not panel.targets.has(panel.cursor) and code in [
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D]:
		# Scrolling can leave the last pointer selection offscreen. Reveal
		# the target on the first press and wait for a second to edit it.
		panel.select(field)
		panel.queue_redraw()
	elif code in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D] and field in panel.FIELDS:
		panel.dial(field,-1 if code in [KEY_LEFT,KEY_A] else 1)
	elif code in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D] and field in ["back","next"]:
		panel.select("back" if field=="next" else "next",true)
		return true
	else:
		return false
	# Offscreen rows aren't in panel.links. Reveal the whole focused row,
	# even after a touch drag left the column between rows.
	if index<=panel.FIELDS.size():
		var top := 54.*index
		var height: float = panel.compact_area.size.y
		panel.compact_scroll = clampf(panel.compact_scroll,top+56.-height,top)
	return true


static func _browse_class(panel, code: int) -> bool:
	if code not in [KEY_UP,KEY_W,KEY_DOWN,KEY_S,KEY_TAB,KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D]:
		return false
	var index := CLASS_ORDER.find(panel.cursor)
	if index<0:
		index = panel.draft.job
	var step := -1 if code in [KEY_UP,KEY_W,KEY_LEFT,KEY_A] else 1
	if code==KEY_TAB or _stacked(panel):
		index = posmod(index+step,CLASS_ORDER.size())
	elif code in [KEY_UP,KEY_W,KEY_DOWN,KEY_S]:
		# Three across, then two wide keys, then the two footer buttons.
		var down := [3,4,4,5,6,0,2]
		var up := [5,6,6,0,2,3,4]
		index = down[index] if step>0 else up[index]
	elif index<JOBS.size():
		index = posmod(index+step,JOBS.size())
	else:
		index = 6 if index==5 else 5
	panel.select(CLASS_ORDER[index],true)
	return true


static func appearance(panel) -> void:
	panel._compact_name(-1.,"name","Character")
	var focus: String = panel.cursor.trim_prefix("+").trim_prefix("-")
	for i in panel.FIELDS.size():
		var field: String = panel.FIELDS[i]
		var y: float = (i+1)*54.-1.
		var rect: Rect2 = panel._compact_row(y)
		if not panel._compact_visible(rect):
			continue
		if focus==field:
			panel.box(rect,Color(panel.lime,.1),4,Color(panel.lime,.6),1)
		if rect.size.x<238.:
			_narrow_choice(panel,rect,field)
		else:
			panel._compact_selector(y,field)
		_steps(panel,rect,field)


static func _narrow_choice(panel, rect: Rect2, field: String) -> void:
	# Stack label and value between the two arrows. The entire middle
	# target advances one step, as it does with a controller.
	var center := rect.grow_individual(-50.,0.,-50.,0.)
	panel.target(field,center)
	panel.button("-"+field,Rect2(rect.position+Vector2(3,3),Vector2(44,44)),"<")
	panel.button("+"+field,Rect2(rect.end-Vector2(47,47),Vector2(44,44)),">")
	var info: Array = panel.INFO[field]
	panel.ink(Rect2(center.position,Vector2(center.size.x,18)),info[0],panel.BODY,15,panel.BONE,1)
	var value := Rect2(center.position+Vector2.DOWN*17.,Vector2(center.size.x-2.,23.))
	panel.ink(value,info[1][panel.draft[field]],panel.CRT,16,panel.lime,1)


static func _steps(panel, rect: Rect2, field: String) -> void:
	# Keep the full-sized arrows. The strip under the value shows where
	# it sits in the cycle, using the live actor's dye and hair palettes.
	var left: float = panel.targets["-"+field].end.x
	var right: float = panel.targets["+"+field].position.x
	var count: int = ConvoyState.LIMITS[field]
	var stride := minf(15.,floorf((right-left-6.)/count))
	if stride<6.:
		return
	var start := roundf((right+left-stride*count)*.5)
	var colors := []
	if field=="tint":
		colors = panel.Actor.TINT
	elif field=="dye":
		colors = panel.Actor.DYES
	for i in count:
		var active: bool = panel.draft[field]==i
		var bar := Rect2(start+i*stride+1.,rect.end.y-(7. if rect.size.x<238. else 10.),stride-3.,4.)
		if active:
			panel.draw_rect(bar.grow(1.),panel.IVORY)
		var tint: Color = Color(colors[i]) if colors else (panel.lime if active else Color(panel.dim,.28))
		panel.draw_rect(bar,tint)


static func perk(job: Dictionary, width: float) -> String:
	var short := width<150.
	var bonus: Dictionary = job.bonus
	if bonus.has("damage"):
		return ("+%d damage" if short else "+%d weapon damage")%bonus.damage
	if bonus.has("vehicle_damage"):
		return ("+%d hull" % bonus.hull) if short else ("+%d vehicle weapon damage" % bonus.vehicle_damage)
	if bonus.has("turret"):
		if width<74.:
			return "+%d turret"%bonus.turret
		return ("+%d turret dmg" if short else "+%d turret damage")%bonus.turret
	if bonus.has("healing"):
		return ("+%d healing" if short else "+%d food healing")%bonus.healing
	if bonus.has("reload"):
		return "Faster reload" if short else "Reload %d ticks faster"%bonus.reload
	return job.effect


static func _card(panel, rect: Rect2, i: int, wide: bool) -> void:
	var job: Dictionary = JOBS[i]
	var id := "job%d"%i
	var chosen: bool = panel.draft.job==i
	var focused: bool = panel.cursor==id
	panel.target(id,rect)
	var fill := Color(panel.lime,.15 if chosen else .045)
	panel.box(rect,fill,4,panel.gold if focused else Color.TRANSPARENT,2)
	if chosen:
		panel.draw_rect(Rect2(rect.position+Vector2(0,5),Vector2(5,rect.size.y-10)),panel.lime)
	var text := rect.grow_individual(-8.,0.,-6.,0.)
	if rect.size.x<76.:
		text = rect.grow_individual(-6.,0.,-2.,0.)
	var line := text
	var detail := rect.size.y>=51.
	if detail:
		line.size.y *= .54
	if wide:
		line = line.grow_individual(-6.,0.,-98.,0.)
		panel.ink(Rect2(text.end.x-96.,text.position.y,88.,text.size.y),job.gun,panel.TYPE,16,panel.BONE,2)
	panel.ink(line,job.title,panel.BODY,24 if wide else 21,panel.lime if chosen else panel.IVORY,0 if wide else 1)
	if detail:
		var sub := Rect2(line.position.x,line.end.y,line.size.x,text.size.y-line.size.y-3.)
		panel.ink(sub,perk(job,sub.size.x),panel.BODY,18 if wide else 16,panel.dim,0 if wide else 1)


static func _damage(panel) -> int:
	var weapon: Dictionary = panel.weapons[panel.draft.job]
	return int(weapon.game_damage)+int(ConvoyState.bonuses(panel.draft).get("damage",0))


static func classes(panel, cells: Array) -> void:
	var list: Rect2 = cells[0]
	var info: Rect2 = cells[2]
	for i in JOBS.size():
		_card(panel,Rect2(list.position+Vector2(0,61+i*68),Vector2(list.size.x,62)),i,true)
	var job: Dictionary = JOBS[panel.draft.job]
	var weapon: Dictionary = panel.weapons[panel.draft.job]
	panel._head(info,job.title)
	panel._pair(info,60,"Weapon",weapon.name)
	panel._pair(info,100,"Armor",job.armor)
	panel._pair(info,140,"Damage",str(_damage(panel)))
	panel._pair(info,180,"AP per shot",str(int(weapon.energy_cost)))
	panel.draw_rect(Rect2(info.position+Vector2(0,230),Vector2(info.size.x,1)),Color(panel.lime,.48))
	panel.ink(Rect2(info.position+Vector2(0,242),Vector2(info.size.x,32)),"CLASS BONUS",panel.TYPE,18,panel.dim)
	panel.paragraph(info.grow_individual(0,-281,0,0),job.effect,panel.BODY,25,panel.BONE)
	hint(panel,Rect2(info.position+Vector2(0,373),Vector2(info.size.x,32)))


static func _stacked(panel) -> bool:
	return panel.compact_area.size.y>=350.


static func kit_line(panel) -> String:
	var job: Dictionary = JOBS[panel.draft.job]
	var weapon: Dictionary = panel.weapons[panel.draft.job]
	var format := "%s / %s  %d dmg · %d AP" if panel.compact_area.size.x<252. else "%s / %s    %d damage · %d AP"
	return format % [weapon.name,job.armor,_damage(panel),weapon.energy_cost]


static func kit_effect(panel) -> String:
	var job: Dictionary = JOBS[panel.draft.job]
	if panel.compact_area.size.x>=252.:
		return job.effect
	var bonus: Dictionary = job.bonus
	if bonus.has("damage"):
		return "+%d weapon dmg · take %d less per hit" % [bonus.damage,bonus.resist]
	if bonus.has("vehicle_damage"):
		return "+%d vehicle damage · +%d hull" % [bonus.vehicle_damage,bonus.hull]
	if bonus.has("turret"):
		return "+%d turret dmg · take %d less per hit" % [bonus.turret,bonus.resist]
	if bonus.has("healing"):
		return "+%d food healing · +%d max HP" % [bonus.healing,bonus.max_hp]
	if bonus.has("reload"):
		return "Reload %d ticks faster · +%d max HP" % [bonus.reload,bonus.max_hp]
	return job.effect


static func compact_classes(panel) -> void:
	# Keep every class and the selected kit visible without a scroll gesture.
	panel.compact_max_scroll = 0.
	panel.compact_scroll = 0.
	var area: Rect2 = panel.compact_area.grow(-7.)
	var stacked := _stacked(panel)
	var rows := 5 if stacked else 2
	var gap := 5.
	var min_height := 44. if area.size.y>=148. else 30.
	var height := clampf((area.size.y-56.-(rows-1)*gap)/rows,min_height,65.)
	for i in JOBS.size():
		var count := 1 if stacked else (3 if i<3 else 2)
		var row := i if stacked else (0 if i<3 else 1)
		var col := 0 if stacked else (i if i<3 else i-3)
		var width := (area.size.x+gap)/count
		var pos := area.position+Vector2(col*width,row*(height+gap))
		_card(panel,Rect2(pos,Vector2(width-gap,height)),i,stacked)
	var top := rows*(height+gap)
	var kit := Rect2(area.position+Vector2(0,top),Vector2(area.size.x,area.size.y-top))
	var job: Dictionary = JOBS[panel.draft.job]
	if kit.size.y>=120.:
		var weapon: Dictionary = panel.weapons[panel.draft.job]
		var equipment := "%s   /   %s" % [weapon.name,job.armor]
		var stats := "%d damage   ·   %d AP" % [_damage(panel),weapon.energy_cost]
		panel.ink(Rect2(kit.position,Vector2(kit.size.x,32)),equipment,panel.BODY,22,panel.lime,1)
		panel.ink(Rect2(kit.position+Vector2.DOWN*32,Vector2(kit.size.x,28)),stats,panel.BODY,20,panel.IVORY,1)
		panel.paragraph(kit.grow_individual(-8,-66,-8,0),job.effect,panel.BODY,19,panel.dim)
		return
	var line := minf(32.,kit.size.y*.5)
	panel.ink(Rect2(kit.position,Vector2(kit.size.x,line)),kit_line(panel),panel.BODY,20,panel.lime,1)
	panel.ink(Rect2(kit.position+Vector2.DOWN*line,Vector2(kit.size.x,line)),kit_effect(panel),panel.BODY,19,panel.IVORY,1)
