extends "res://first_watch/ui/panel.gd"

signal signed(profile: Dictionary)
signal leave
const Identity = preload("res://first_watch/ui/identity.gd")
const Cast = preload("res://first_watch/story/roster.gd")
const Actor = preload("res://first_watch/actors/actor.gd")
const Flag = preload("res://first_watch/ui/colors.gd")
const Crew = ConvoyState.CREW
const PAGES := ["Identity","Class","Convoy","Right hand","Review"]
const INITIAL := ["body","job0","origin2","ticket","next"]
const FIELDS := ["body","skin","hair","tint","beard","dye"]
const NUMBERS := ["job","origin","aim"]
const INFO := {
	"body":["Body",["Build A","Build B"]],
	"skin":["Complexion",["Fair","Light","Warm","Tan","Brown","Deep"]],
	"hair":["Hair",["Side part","Buzz cut","Twin knots","Long","Shaved"]],
	"tint":["Hair color",["Black","Brown","Copper","Honey","Grey","Silver"]],
	"beard":["Beard",["None","Pointed"]],
	"dye":["Cloth",["Ochre","Rust","Sage","Petrol","Slate","Bone"]],
	"mark":["Emblem",Flag.SIGNS],
	"pattern":["Pattern",Flag.CUTS]
}
var page := 0
var draft := ConvoyState.DEFAULT.duplicate()
var face := preload("res://first_watch/ui/preview.gd").new()
var entry := preload("res://first_watch/ui/nameplate.gd").new()
var near_view := true
var drag := false
var drag_owner := -2
var last_x := 0.0
var frame := Rect2()
var edit_field := "name"
var page_box := Rect2()
var weapons := []
var provisional := false
var compact_scroll := 0.
var compact_max_scroll := 0.
var compact_area := Rect2()
var scroll_finger := -2
var scroll_start := 0.
var scroll_previous := 0.
var scrolling := false


func _ready() -> void:
	super()
	fit_authored()
	add_child(face)
	add_child(entry)
	entry.feedback.connect(feedback.emit)
	entry.chosen.connect(func(text: String):
		draft[edit_field] = text
		queue_redraw())
	command.connect(_click)
	hide()


func open(profile: Dictionary, weapon_rows: Array, alternate := false) -> void:
	draft = profile.duplicate() if profile else ConvoyState.DEFAULT.duplicate()
	weapons = weapon_rows
	provisional = alternate
	show()
	go(0)


func go(number: int) -> void:
	page = clampi(number,0,4)
	near_view = page in [0,3]
	face.spin = .21
	drag = false
	drag_owner = -2
	compact_scroll = 0.
	scroll_finger = -2
	scrolling = false
	var id: String = INITIAL[page]
	if page==1:
		id = "job%d" % draft.job
	elif page==2:
		id = "origin%d" % draft.origin
	elif page==3:
		id = draft.deputy
	reset(id)
	update_model()


func update_model() -> void:
	if page==2:
		face.idle()
	else:
		var outfit: Dictionary = Cast.LOOKS[draft.deputy] if page==3 else ConvoyState.dressed(draft)
		face.present(outfit,near_view)
	queue_redraw()


func dial(key: String, step: int) -> void:
	draft[key] = posmod(draft[key]+step,ConvoyState.LIMITS[key])
	select(key)
	feedback.emit("step")
	update_model()


func _click(id: String) -> void:
	if id in ["scroll_up","scroll_down"]:
		if page==4:
			# Review draws whole cards at content offsets 0, 120 and 240.
			# Footer steps land on real cards, even after arbitrary touch drag.
			var next_offset := 0. if id=="scroll_up" else compact_max_scroll
			for anchor in [0.,minf(120.,compact_max_scroll),minf(240.,compact_max_scroll),compact_max_scroll]:
				if id=="scroll_up":
					if anchor<compact_scroll-.5:
						next_offset = anchor
				elif anchor>compact_scroll+.5:
					next_offset = anchor
					break
			compact_scroll = next_offset
		else:
			var step := minf(144.,maxf(1.,compact_area.size.y-57.))
			compact_scroll = clampf(compact_scroll+(-step if id=="scroll_up" else step),0.,compact_max_scroll)
		feedback.emit("step")
		queue_redraw()
		return
	if id in ["back","next"]:
		if id=="back" and page==0:
			leave.emit()
		elif id=="next" and page==4:
			if ConvoyState.valid_profile(draft):
				signed.emit(draft.duplicate())
			return
		else:
			go(page+(-1 if id=="back" else 1))
		feedback.emit("close" if id=="back" else "click")
		return
	if id.begins_with("tab"):
		go(int(id[-1]))
		feedback.emit("step")
		return
	if id in ["name","company"]:
		edit_field = id
		entry.start(draft[id],id=="company")
	elif id=="zoom":
		near_view = not near_view
	elif id in ["turn_left","turn_right"]:
		face.turn((-.36 if id=="turn_left" else .36))
	elif id in Crew:
		draft.deputy = id
	elif id.begins_with("chip:"):
		var key := id.get_slice(":",1)
		draft[key] = int(id.get_slice(":",2))
		select(key)
	elif id in ConvoyState.LIMITS or id[0] in ["+","-"]:
		dial(id.trim_prefix("+").trim_prefix("-"),-1 if id[0]=="-" else 1)
		return
	else:
		for key in NUMBERS:
			if id.begins_with(key):
				draft[key] = int(id[-1])
	feedback.emit("click")
	update_model()


func ink(r: Rect2, words: String, font: Font, px: int, color: Color, align := 0, shade := false) -> void:
	# The same tabs, page heading and footer stay at physical pixel size
	# throughout registration. Leave the other pages' content styling alone.
	if compact_layout and (page<=1 or r.end.y<=92. or r.position.y>=size.y-58.):
		Identity.mobile_text(self,r,words,font,px,color,align,shade)
	else:
		super(r,words,font,px,color,align,shade)


func keypress(code: int, event: InputEvent) -> bool:
	if code in [KEY_ESCAPE,KEY_BACKSPACE,KEY_Q]:
		activate("back")
	elif page<=1 and Identity.navigate(self,code):
		return true
	elif code==KEY_E or (code in [KEY_ENTER,KEY_KP_ENTER] and not using_pad and not cursor in ["name","company","back"]):
		activate("next")
	elif code in [KEY_Z,KEY_X] and page!=2:
		activate("zoom")
	elif code==KEY_BRACKETLEFT and page!=2:
		activate("turn_left")
	elif code==KEY_BRACKETRIGHT and page!=2:
		activate("turn_right")
	elif compact_layout and page in [2,3] and preload("res://first_watch/ui/convoy_registration.gd").compact_key(self,code):
		return true
	elif code in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D]:
		var key := cursor.trim_prefix("-").trim_prefix("+")
		var way := -1 if code in [KEY_LEFT,KEY_A] else 1
		if key in ConvoyState.LIMITS:
			dial(key,way)
		else:
			move_cursor(way)
	elif code in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		activate(cursor)
	else:
		return super(code,event)
	return true


func handle(event: InputEvent) -> void:
	if entry.visible:
		entry.handle(event)
		return
	if compact_layout:
		if event is InputEventScreenTouch:
			if scroll_finger!=-2:
				# The scroll candidate owns the contact until lift/cancel.
				# A second finger cannot confirm a class or the footer.
				if event.index!=scroll_finger or (event.pressed and not event.canceled):
					return
				var consumed := scrolling
				scroll_finger = -2
				scrolling = false
				if consumed:
					_release()
					queue_redraw()
					return
			elif event.pressed and not event.canceled and compact_area.has_point(event.position) and pointer_owner==-2 and not drag:
				scroll_finger = event.index
				scroll_start = event.position.y
				scroll_previous = scroll_start
				scrolling = false
		elif event is InputEventScreenDrag and scroll_finger!=-2:
			if event.index!=scroll_finger:
				return
			if scrolling or absf(event.position.y-scroll_start)>8.:
				scrolling = true
				# Keep ownership until the real release; a scroll never activates.
				pressed = ""
				compact_scroll = clampf(compact_scroll-(event.position.y-scroll_previous),0.,compact_max_scroll)
				queue_redraw()
			else:
				# Sub-threshold vertical motion can still leave the pressed row
				# horizontally. Let the shared panel invalidate that tap.
				super(event)
			scroll_previous = event.position.y
			return
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT:
			if frame.has_point(event.position) and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				if event.pressed and near_view!=(event.button_index==MOUSE_BUTTON_WHEEL_UP):
					activate("zoom")
				return
		else:
			var owner: int = event.index if event is InputEventScreenTouch else -1
			if drag:
				if owner==drag_owner and (not event.pressed or event.canceled):
					drag = false
					drag_owner = -2
				return
			if event.pressed and not event.canceled and pointer_owner==-2 and page!=2 and frame.has_point(event.position):
				drag = true
				drag_owner = owner
				last_x = event.position.x
				return
	if drag and (event is InputEventMouseMotion or event is InputEventScreenDrag):
		var owner: int = event.index if event is InputEventScreenDrag else -1
		if owner==drag_owner:
			face.turn((event.position.x-last_x)*.013)
			last_x = event.position.x
		return
	super(event)


func _release() -> void:
	super()
	drag = false
	drag_owner = -2
	scroll_finger = -2
	scrolling = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		drag = false
		drag_owner = -2
		scroll_finger = -2
		scrolling = false
		_release()
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree() and is_instance_valid(face):
		face.idle()


func panel_frame() -> void:
	layout()
	frame = Rect2()
	page_box = Rect2(((size-Vector2(1230,678))*.5).round(),Vector2(1230,678))
	var p := page_box.position
	draw_rect(Rect2(Vector2.ZERO,size),Color("0b0907e6"))
	casework(page_box)
	ink(Rect2(p+Vector2(37,15),Vector2(115,48)),"TX-77",LABEL,34,gold,0,true)
	for i in PAGES.size():
		var id := "tab%d" % i
		var rect := Rect2(p+Vector2(176+i*205,19),Vector2(193,46))
		target(id,rect.grow(4),false)
		rect = relief(rect,page==i,page==i or cursor==id)
		ink(rect,"0%d   %s" % [i+1, PAGES[i].to_upper()],LABEL,23,IVORY if page==i else gold,1,true)
	draw_rect(Rect2(p.x+12,p.y+82,1206,2),BLACK)
	draw_rect(Rect2(p.x+12,p.y+84,1206,1),RIM)


func bottom() -> void:
	var p := page_box.position
	draw_rect(Rect2(p.x+12,p.y+586,1206,1),SHADOW)
	draw_rect(Rect2(p.x+12,p.y+588,1206,1),RIM)
	button("back",Rect2(p+Vector2(37,606),Vector2(157,47)),"Back")
	var hint := way("Tap the arrows to change a row.","Arrows   Change       Q   Back       E   Next","")
	if page in [1,2,3]:
		hint = way("Tap a card to choose it.","Arrows   Browse       Space   Choose       E   Next","")
	if page==4:
		hint = "Choose any tab above to revise your record."
	if using_pad:
		hint = "D-pad   Browse      A   Choose      LB   Back      RB   Next"
	ink(Rect2(p+Vector2(203,605),Vector2(720,48)),hint,BODY,22,BONE,1,true)
	button("next",Rect2(p+Vector2(931,603),Vector2(257,54)),PAGES[page+1] if page<4 else "Take command",true)
