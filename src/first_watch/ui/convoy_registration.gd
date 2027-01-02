extends RefCounted

# Pages 3 and 4 of the TX-77. A preview only, even when returning from Review.
const Flag = preload("res://first_watch/ui/colors.gd")
const Cast = preload("res://first_watch/story/roster.gd")
const Orders = preload("res://first_watch/play/commission.gd")
const DIALS := ["mark","flag","pattern"]
# Compact, actionable faction briefs. Keep the original voiced lead/story
# and all route IDs unchanged; this is the deputy selection preview only.
const DEPUTY_BRIEFS := {
	"ticket":"Stockyards: track the ledger",
	"vance":"Mission: trace the blood list",
	"pilar":"Hillsboro: parts for the rig",
	"deacon":"Capitol: trace missing patrol",
	"lyle":"Wattz: trace the live signal",
	"nettie":"Canyon Dam: food and the girl"
}
const EFFECTS := {
	"healing":"+%d HP from food",
	"damage":"+%d weapon damage",
	"metal":"+%d metal per junk batch",
	"turret":"+%d turret damage",
	"max_hp":"+%d max HP",
	"provisions":"+%d food & water per repaired truck run",
	"reactor":"+%d power from No. 6",
	"discount":"-%d cap per yard purchase",
	"hull":"+%d truck hull",
	"resist":"-%d damage taken per hit"
}


static func effect(row: Dictionary, totals := {}) -> String:
	# Each origin, aspiration and deputy contributes one modifier.
	var key: String = row.bonus.keys()[0]
	return EFFECTS[key] % totals.get(key,row.bonus[key])


# The compact panel is already in physical pixels. Viewport font sampling
# would shrink these glyphs to 1/4 resolution on a 320 px portrait screen.
static func _text(ui, r: Rect2, words: String, face: Font, px: int, color: Color, align := 0) -> void:
	if not ui.compact_layout:
		ui.ink(r,words,face,px,color,align)
		return
	while px>12 and ui.type_size(face,words,px).x>r.size.x:
		px -= 1
	var baseline := Vector2(r.position.x,r.get_center().y+(face.get_ascent(px)-face.get_descent(px))*.5)
	ui.draw_string(face,baseline.round(),words,align,r.size.x,px,color,
		TextServer.JUSTIFICATION_WORD_BOUND|TextServer.JUSTIFICATION_KASHIDA,
		TextServer.DIRECTION_AUTO,TextServer.ORIENTATION_HORIZONTAL,1.)


static func _choice(ui, r: Rect2, id: String, row: Dictionary, selected: bool) -> void:
	var small: bool = ui.compact_layout
	if small and not ui._compact_visible(r):
		return
	ui.target(id,r)
	var focus: bool = ui.cursor==id
	if selected or focus:
		ui.box(r,Color(ui.lime,.15 if selected else .05),4,ui.gold if focus else Color.TRANSPARENT,2)
	var tight := small and r.size.x<210.
	var at := Vector2(r.position.x+15,r.position.y+13 if tight else r.get_center().y)
	ui.draw_circle(at,7,ui.lime if selected else ui.dim,false,1.5,true)
	if selected:
		ui.draw_circle(at,4,ui.lime,true,-1,true)
	var top := Rect2(r.position+Vector2(30,0),Vector2(r.size.x-39,r.size.y*.50))
	var note := Rect2(top.position+Vector2(0,top.size.y-1),top.size)
	if tight:
		note = note.grow_individual(22,0,2,0)
	var title: String = row.get("title",row.get("name",""))
	var detail := effect(row)
	if small and row.bonus.has("provisions"):
		title += " / Truck runs"
		detail = "+%d food & water after repair"%row.bonus.provisions
	var aside: String = row.get("role","")
	if selected:
		var key: String = row.bonus.keys()[0]
		var total: int = ConvoyState.bonuses(ui.draft)[key]
		if total!=row.bonus[key]:
			aside = ("-" if key=="resist" else "+")+str(total)+" total"
	if aside and ui.type_size(ui.BODY,aside,12).x<=top.size.x*.48:
		var span := minf(top.size.x*.48,ui.type_size(ui.BODY,aside,18).x+2)
		_text(ui,Rect2(top.end.x-span,top.position.y,span,top.size.y),aside,ui.BODY,18,ui.gold,2)
		top.size.x -= span+6
	_text(ui,top,title,ui.LABEL,21 if small else 24,ui.lime if selected else ui.BONE)
	_text(ui,note,detail,ui.BODY,18 if small else 20,ui.IVORY if selected else ui.dim)


static func flag_rect(space: Rect2) -> Rect2:
	# Match the live banner viewport, including on tall handsets.
	var cloth := Vector2(576,352)
	var extent := cloth*minf(space.size.x/cloth.x,space.size.y/cloth.y)
	return Rect2(space.get_center()-extent*.5,extent)


static func banner(ui, space: Rect2) -> void:
	var cloth := flag_rect(space)
	ui.box(cloth.grow(4),ui.BLACK,3,ui.RIM,1)
	Flag.paint(ui,cloth,ui.draft)
	ui.scan(cloth,.035)


static func _palettes(ui, r: Rect2) -> void:
	# Reuse enrollment's chip action. Draw the chosen emblem and cut in all
	# six schemes so a single press can replace a series of dial steps.
	var sample: Dictionary = ui.draft.duplicate()
	var width := r.size.x/Flag.SCHEMES.size()
	for i in Flag.SCHEMES.size():
		var tile := Rect2(r.position+Vector2(i*width,0),Vector2(width,r.size.y))
		var id := "chip:flag:%d"%i
		ui.target(id,tile,false)
		var cloth := flag_rect(tile.grow(-5))
		ui.box(cloth.grow(3),ui.BLACK,3,ui.lime if ui.draft.flag==i else ui.RIM,2)
		sample.flag = i
		Flag.paint(ui,cloth,sample)


static func group(ui, p: Vector2) -> void:
	var cells: Array = ui._triptych(p,"Origin",false)
	var left: Rect2 = cells[0]
	var mid: Rect2 = cells[1]
	var right: Rect2 = cells[2]
	for i in ConvoyState.ORIGINS.size():
		var r := Rect2(left.position+Vector2(0,57+i*75),Vector2(left.size.x,70))
		_choice(ui,r,"origin%d"%i,ConvoyState.ORIGINS[i],ui.draft.origin==i)
	ui._head(right,"Aspiration")
	for i in ConvoyState.AIMS.size():
		var r := Rect2(right.position+Vector2(0,57+i*70),Vector2(right.size.x,65))
		_choice(ui,r,"aim%d"%i,ConvoyState.AIMS[i],ui.draft.aim==i)
	ui._head(left.grow_individual(0,-295,0,0),"Convoy name")
	ui._name(Rect2(left.position+Vector2(0,349),Vector2(left.size.x,55)),"company","")
	banner(ui,Rect2(mid.position+Vector2(7,6),Vector2(mid.size.x-14,151)))
	_palettes(ui,Rect2(mid.position+Vector2(0,162),Vector2(mid.size.x,44)))
	ui.ink(Rect2(mid.position+Vector2(0,207),Vector2(mid.size.x,28)),"Raised at camp when you sign",ui.BODY,19,ui.dim,1)
	for i in 3:
		ui._selector(Rect2(mid.position+Vector2(0,241+i*58),Vector2(mid.size.x,54)),DIALS[i],true)
	ui.draw_rect(Rect2(right.position+Vector2(0,344),Vector2(right.size.x,1)),Color(ui.lime,.54))
	var stock := Orders.STOCK
	var count := ConvoyState.SIZE
	var rations := "%d days of water    /    %d days of food" % [stock.water/count,stock.food/count]
	ui.ink(Rect2(right.position+Vector2(0,349),Vector2(right.size.x,26)),"STARTING RATIONS   /   %d PEOPLE"%count,ui.LABEL,18,ui.gold)
	ui.ink(Rect2(right.position+Vector2(0,375),Vector2(right.size.x,29)),rations,ui.BODY,21,ui.BONE)


static func deputies(ui, p: Vector2) -> void:
	var cells: Array = ui._triptych(p,"Choose a deputy")
	var left: Rect2 = cells[0]
	var right: Rect2 = cells[2]
	var selected: String = ui.draft.deputy
	var i := 0
	for id in ConvoyState.CREW:
		var r := Rect2(left.position+Vector2(0,57+i*58),Vector2(left.size.x,54))
		_choice(ui,r,id,ConvoyState.CREW[id],selected==id)
		i += 1
	var who: Dictionary = ConvoyState.CREW[selected]
	ui._head(right,who.name)
	ui.ink(Rect2(right.position+Vector2(0,54),Vector2(right.size.x,33)),who.role,ui.LABEL,24,ui.gold)
	ui.paragraph(right.grow_individual(0,-97,0,0),Cast.PITCH[selected],ui.BODY,23,ui.BONE)
	var total := effect(who,ConvoyState.bonuses(ui.draft))
	var heading := "Combined bonus" if total!=effect(who) else "Deputy bonus"
	ui._head(right.grow_individual(0,-215,0,0),heading)
	ui.ink(Rect2(right.position+Vector2(0,269),Vector2(right.size.x,45)),total,ui.BODY,28,ui.IVORY)
	ui.draw_rect(Rect2(right.position+Vector2(0,328),Vector2(right.size.x,1)),Color(ui.lime,.54))
	ui.ink(Rect2(right.position+Vector2(0,339),Vector2(right.size.x,32)),"Lead   /   "+DEPUTY_BRIEFS[selected],ui.BODY,22,ui.gold)
	ui.ink(Rect2(right.position+Vector2(0,373),Vector2(right.size.x,30)),"All six routes stay open.",ui.BODY,20,ui.dim)


static func compact_banner(ui, frame: Rect2) -> void:
	ui.glass(frame)
	var space := frame.grow(-12.)
	var origin := Rect2(space.position,Vector2(space.size.x,23))
	var aim := Rect2(space.position+Vector2(0,space.size.y-23),origin.size)
	if space.size.x>space.size.y*2.:
		var split := space.size.x*.48
		banner(ui,Rect2(space.position,Vector2(split-4,space.size.y)))
		origin = Rect2(space.position+Vector2(split+6,space.size.y*.5-29),Vector2(space.size.x-split-6,26))
		aim = Rect2(origin.position+Vector2(0,30),origin.size)
	else:
		banner(ui,space.grow_individual(0,-28,0,-28))
	_text(ui,origin,ConvoyState.ORIGINS[ui.draft.origin].title,ui.LABEL,21,ui.gold,1)
	_text(ui,aim,ConvoyState.AIMS[ui.draft.aim].title,ui.LABEL,21,ui.lime,1)


static func _line(ui, offset: float, words: String, color: Color) -> void:
	var rect: Rect2 = ui._compact_row(offset,26.)
	if ui._compact_visible(rect):
		_text(ui,rect.grow_individual(-7,0,-7,0),words,ui.LABEL,20,color)


static func _dial(ui, r: Rect2, id: String) -> void:
	if not ui._compact_visible(r):
		return
	var value: int = ui.draft[id]
	var label: String = "Palette" if id=="flag" else ui.INFO[id][0]
	var word: String = Flag.SCHEMES[value][0] if id=="flag" else ui.INFO[id][1][value]
	# Stack the label over the value so Switch rails fits at 432×320.
	var center := r.grow_individual(-47.,0.,-47.,0.)
	var focused: bool = ui.cursor==id
	ui.target(id,center)
	if focused:
		ui.box(center.grow(-1.),Color(ui.lime,.11),4,ui.gold,2)
	var title := center.grow_individual(-4.,-2.,-4.,-28.)
	var value_box := center.grow_individual(-4.,-20.,-4.,-2.)
	_text(ui,title,label,ui.BODY,17,ui.gold if focused else ui.dim,1)
	_text(ui,value_box,word,ui.LABEL,22,ui.lime,1)
	for side in ["-","+"]:
		var key: String = side+id
		var at := Rect2(r.position+Vector2(0 if side=="-" else r.size.x-44.,3),Vector2(44,44))
		# Three touch targets, one stop in the controller's vertical order.
		ui.target(key,at.grow(3),false)
		var face: Rect2 = ui.relief(at,ui.push(key),ui.cursor==key)
		_text(ui,face,"<" if side=="-" else ">",ui.CRT,20,ui.gold,1)


# Controller navigation must see the same rows as the scroll viewport.
static func _offsets(page: int) -> Dictionary:
	var rows := {}
	if page==3:
		for id in ConvoyState.CREW:
			rows[id] = rows.size()*54.
		return rows
	rows.company = 0.
	for i in ConvoyState.ORIGINS.size():
		rows["origin%d"%i] = 82.+i*54.
	for i in ConvoyState.AIMS.size():
		rows["aim%d"%i] = 272.+i*54.
	for i in DIALS.size():
		rows[DIALS[i]] = 516.+i*54.
	return rows


static func _reveal(ui, y: float) -> void:
	var bounds: Rect2 = ui._compact_row(y).grow(3.)
	var shift := minf(0.,bounds.position.y-ui.compact_area.position.y)+maxf(0.,bounds.end.y-ui.compact_area.end.y)
	ui.compact_scroll = clampf(ui.compact_scroll+shift,0.,ui.compact_max_scroll)


static func _page_rows(ui) -> Dictionary:
	# Returning from Review and rotating the device can hide the focused row.
	# A finger scrolling the page still has full control of its position.
	var rows := _offsets(ui.page)
	if ui.using_pad and rows.has(ui.cursor):
		_reveal(ui,rows[ui.cursor])
	return rows


static func compact_key(ui, code: int) -> bool:
	var active: String = ui.cursor.trim_prefix("-").trim_prefix("+")
	var rows := _offsets(ui.page)
	if not rows.has(active):
		return false
	var confirm: bool = code==KEY_SPACE or (ui.using_pad and code in [KEY_ENTER,KEY_KP_ENTER])
	var horizontal := code in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D]
	var next := active
	if confirm or (horizontal and active in DIALS):
		# A drag can hide a focused row before the next frame rebuilds targets.
		if ui.targets.has(ui.cursor) and ui._compact_visible(ui._compact_row(rows[active])):
			return false
		if ui.page==3:
			next = ui.draft.deputy
		elif active.begins_with("origin"):
			next = "origin%d"%ui.draft.origin
		elif active.begins_with("aim"):
			next = "aim%d"%ui.draft.aim
	elif horizontal or code in [KEY_UP,KEY_W,KEY_DOWN,KEY_S,KEY_TAB]:
		var step := -1 if code in [KEY_LEFT,KEY_A,KEY_UP,KEY_W] else 1
		var index := rows.keys().find(active)+step
		if index<0 or index>=rows.size():
			# A canceled tap can leave a pointer-only arrow under focus.
			ui.select(active)
			return false
		next = rows.keys()[index]
	else:
		return false
	_reveal(ui,rows[next])
	ui.select(next,true)
	ui.queue_redraw()
	return true


static func compact_group(ui) -> void:
	var rows := _page_rows(ui)
	var name_box: Rect2 = ui._compact_row(rows.company)
	if ui._compact_visible(name_box):
		ui.target("company",name_box)
		var face: Rect2 = ui.relief(name_box,ui.push("company"),ui.cursor=="company")
		_text(ui,face.grow(-6),"Convoy   /   "+ui.draft.company,ui.LABEL,22,ui.gold,1)
	_line(ui,54.,"ORIGIN",ui.gold)
	for i in ConvoyState.ORIGINS.size():
		var id := "origin%d"%i
		_choice(ui,ui._compact_row(rows[id]),id,ConvoyState.ORIGINS[i],ui.draft.origin==i)
	_line(ui,244.,"ASPIRATION",ui.lime)
	for i in ConvoyState.AIMS.size():
		var id := "aim%d"%i
		_choice(ui,ui._compact_row(rows[id]),id,ConvoyState.AIMS[i],ui.draft.aim==i)
	_line(ui,488.,"FLAG   /   RAISED AT CAMP",ui.gold)
	for id in DIALS:
		_dial(ui,ui._compact_row(rows[id]),id)


static func compact_deputies(ui) -> void:
	var rows := _page_rows(ui)
	var selected: String = ui.draft.deputy
	for id in ConvoyState.CREW:
		_choice(ui,ui._compact_row(rows[id]),id,ConvoyState.CREW[id],selected==id)
	var who: Dictionary = ConvoyState.CREW[selected]
	_line(ui,324.,who.name+"   /   "+who.role,ui.gold)
	_line(ui,355.,"Total   /   "+effect(who,ConvoyState.bonuses(ui.draft)),ui.lime)
	_line(ui,397.,"Lead   /   "+DEPUTY_BRIEFS[selected],ui.gold)
	_line(ui,428.,"All six routes stay open.",ui.BONE)
