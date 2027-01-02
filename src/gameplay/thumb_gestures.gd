extends RefCounted

# One owner per contact and per button. A stick or dedicated look contact
# keeps its role across the screen, even when it crosses an action button.
const Layout = preload("res://gameplay/thumbs_portrait_layout.gd")
const DEAD_ZONE := .16
var taps := {}
var drive_presses := {}
var first_shot := 0
var repeat_wait := 0
var firing_weapon := ""
var page_down: InputEventScreenTouch
var page_index := -1
var page_dragged := false
var title_owner := -1
var title_action := ""
var map_fingers := {}


func reset() -> void:
	taps.clear()
	drive_presses.clear()
	first_shot = 0
	repeat_wait = 0
	page_down = null
	page_dragged = false
	title_owner = -1
	map_fingers.clear()


# A reading page retains one touch owner. A drag is not a page turn,
# even if that same finger returns to its original point before lifting.
func page_touch(game, event: InputEvent) -> void:
	var slop := clampf(game.get_viewport().get_visible_rect().size.y/720.*24.,12.,48.)
	if event is InputEventScreenDrag:
		if page_down and event.index==page_down.index and (not event.position.is_finite() or event.position.distance_to(page_down.position)>slop):
			page_dragged = true
		return
	if not event is InputEventScreenTouch:
		return
	if event.pressed and not event.canceled:
		if not page_down and event.position.is_finite():
			page_down = event.duplicate()
			page_index = game.news.page
			page_dragged = false
	elif page_down and event.index==page_down.index:
		if not event.canceled and not page_dragged and event.position.is_finite() and event.position.distance_to(page_down.position)<=slop and game.news.page==page_index:
			Layout.page_touch(game,page_down)
		page_down = null
		page_dragged = false


# After canceling a stock load, Thumbs still owns raw touch and mouse
# emulation is off. Only the stock title expects a mouse click here.
func stock_title(t, event: InputEvent) -> bool:
	var host = t.game.get_parent().get_parent()
	var desk = host.menu
	if host.startup or not desk.campaign_entry() or desk.exploring or Input.emulate_mouse_from_touch:
		title_owner = -1
		return false
	var title = desk.front_page
	var point: Vector2 = event.position
	if not title.compact_frame().is_empty():
		point = desk.get_global_transform_with_canvas().affine_inverse()*point
	var action := ""
	if title.leaf>=0:
		action = "credits_"+str(title.leaf)
	else:
		var rows: Array = title.rows()
		for i in rows.size():
			if title.box(i).has_point(point):
				action = rows[i][1]
				break
	if event is InputEventScreenDrag:
		if event.index==title_owner and action!=title_action:
			title_action = ""
	elif event.pressed and not event.canceled:
		if title_owner<0:
			title_owner = event.index
			title_action = action
	elif event.index==title_owner:
		title_owner = -1
		if not event.canceled and action and action==title_action:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			click.position = event.position
			desk.handle(click)
	return true


func tick(t) -> void:
	if t.mode=="drive" and not drive_presses.is_empty():
		# A tap completed between polls was visible to DriveInput for
		# exactly one sample. Contacts still down remain ordinary holds.
		for action in drive_presses:
			t.held.erase(action)
		drive_presses.clear()
		t.fire = t.held.values().has("fire")
	if t.mode!="walk":
		return
	if not (t.fire or first_shot or t.aim):
		return
	# A tap or hold belongs to the equipped weapon at press time.
	var ready: bool = t.game.armory.can_aim()
	if (t.fire or first_shot) and (not ready or firing_weapon!=t.game.weapon.id):
		if t.fire:
			t.held.erase(t.held.find_key("fire"))
		t.fire = false
		first_shot = 0
	if not ready:
		t.aim = false
		return
	if t.aim:
		t.game.armory.aiming = true
	repeat_wait = maxi(0,repeat_wait-1)
	# Retain a quick tap for the normal early-click window. Repeats never
	# queue in PlayerInput during cooldown, so a lift ends them immediately.
	# The magazine can still be in the player's hand after cooldown ends.
	if (first_shot>0 or (t.fire and repeat_wait==0)) and t.game.delay==0 and t.game.seat==0:
		first_shot = 0
		repeat_wait = t.REPEAT
		t.settle_aim()
		t.click(Vector2.ZERO)
	else:
		first_shot = maxi(0,first_shot-1)


# A yard door's label is shared by every matching placed door.
# This query is limited to the existing 3 m yard interaction route.
func yard_door_owner(t) -> int:
	if t.walk_focus not in ["Open door","Close door"]:
		return 0
	var body = t.game.aim(3)
	if not body is StaticBody3D or body.get_meta("piece","")!="gate_door":
		return 0
	if t.game.yard.placed.get(body.position)!=body:
		return 0
	return body.get_instance_id()


func press(t, finger: int, at: Vector2) -> void:
	if finger==t.stick or finger==t.gaze or t.held.has(finger) or not at.is_finite():
		return
	t.lay()
	var bar: bool = t.mode=="build" and t.game.yard.bar.hit_bar(at)
	if bar and t.held.values().has("bar"):
		return
	for item in t.pads:
		if at.distance_to(item.at)>item.r*1.18:
			continue
		# A fresh press can take over a completed, still unpolled tap.
		t.held.erase(item.id)
		if t.held.values().has(item.id):
			return
		if t.mode=="walk" and item.id in ["fire","aim"] and not t.game.armory.can_aim():
			return
		t.held[finger] = item.id
		if t.mode=="drive" and item.id in ["fire","bomb"]:
			drive_presses[item.id] = true
		match item.id:
			"fire":
				t.fire = true
				repeat_wait = 0
				if t.mode=="walk":
					first_shot = t.route.EARLY_TICKS
					firing_weapon = t.game.weapon.id
			"act": t.click(at)
			"gas","brake","hand","boost","bomb": pass
			_:
				# JUMP stays immediate. The build tools and overlays keep
				# their own dispatch, including the guarded salvage/Bell path.
				if t.mode in ["walk","drive"] and item.id!="Space":
					taps[finger] = item.duplicate()
					if item.id=="E" and t.mode=="walk":
						taps[finger].focus = t.walk_focus
						var door_owner := yard_door_owner(t)
						if door_owner!=0:
							taps[finger].yard_door_owner = door_owner
				elif item.id=="N":
					# The yard map gives way to the whole state.
					t.game.overview.toggle()
					t.key(KEY_N)
				else:
					t.key(OS.find_keycode_from_string(item.id))
		return
	if bar:
		if t.game.yard.bar.press(at):
			t.held[finger] = "bar"
	elif t.mode=="atlas":
		map_fingers[finger] = at
		t.game.corridor.atlas.point(at)
	elif t.mode not in ["walk","build","drive"]:
		t.click(at)
	elif at.x<t.size.x*.42:
		if t.stick<0:
			t.stick = finger
			t.root = at
	elif t.gaze<0:
		t.gaze = finger


func lift(t, finger: int, at: Vector2, canceled: bool) -> void:
	var id: String = t.held.get(finger,"")
	t.held.erase(finger)
	map_fingers.erase(finger)
	if drive_presses.has(id) and not canceled:
		# DriveInput reads actions by value. Key this one-poll pulse by
		# action instead of retaining a released (and reusable) finger.
		t.held[id] = id
		return
	if finger==t.stick:
		t.stick = -1
		t.axis = Vector2.ZERO
		t.sprint = false
	if finger==t.gaze:
		t.gaze = -1
	match id:
		"bar":
			if canceled:
				t.game.yard.bar.cancel()
			else:
				t.game.yard.bar.lift(at)
		"fire":
			t.fire = false
			if canceled:
				first_shot = 0
		"act": t.game.yard.hand.pull = false
	if not taps.has(finger):
		return
	var item: Dictionary = taps[finger]
	taps.erase(finger)
	if canceled or not at.is_finite() or at.distance_to(item.at)>item.r*1.18:
		return
	# USE can disappear or change while the other thumb steers.
	t.lay()
	if item.has("focus") and item.focus!=t.walk_focus:
		return
	if item.has("yard_door_owner") and item.yard_door_owner!=yard_door_owner(t):
		return
	for live in t.pads:
		if live.id==id and live.at==item.at and live.r==item.r:
			match id:
				"aim":
					t.aim = not t.aim and t.game.armory.can_aim()
					t.game.armory.aiming = t.aim
				"swap": GunShelf.cycle(t.game,t.key)
				_: t.key(OS.find_keycode_from_string(id))
			return


func drag(t, finger: int, at: Vector2, by: Vector2) -> void:
	if not at.is_finite() or not by.is_finite() or t.size.y<=0:
		return
	if map_fingers.has(finger):
		var others := map_fingers.keys().filter(func(f): return f!=finger)
		if others.is_empty():
			t.game.corridor.atlas.pan(by)
		else:
			# Two fingers spread the map about the one that holds still.
			var held: Vector2 = map_fingers[others[0]]
			t.game.corridor.atlas.magnify(maxf(1,held.distance_to(at))/maxf(1,held.distance_to(map_fingers[finger])),held)
		map_fingers[finger] = at
	elif taps.has(finger):
		var item: Dictionary = taps[finger]
		if at.distance_to(item.at)>item.r*1.18:
			taps.erase(finger)
	elif finger==t.stick:
		var radius := Layout.stick_radius(t.size)
		var pull: Vector2 = (at-t.root)/radius
		var length := pull.length()
		t.axis = pull.normalized()*clampf((length-DEAD_ZONE)/(1.-DEAD_ZONE),0.,1.)
		t.sprint = length>1.35 and pull.y<-.8
		if length>1.7:
			t.root = at-pull.limit_length(1.7)*radius
	elif t.held.get(finger,"")=="bar":
		t.game.yard.bar.drag(at)
	elif finger==t.gaze or (t.gaze<0 and t.held.get(finger,"") in ["fire","act"]):
		# First Watch Settings and the existing Field Pad each adjust look.
		var feel: float = t.front.feel
		if t.game.watch:
			feel = clampf(feel*GameSettings.sensitivity,.2,4.)
		if t.mode=="drive":
			t.game.car.look(by*(2.2/t.size.y*feel))
		elif t.mode in ["walk","build"]:
			var rate: float = 2.5/maxf(t.size.x,t.size.y)*feel*(.5 if t.aim else 1.0)
			if t.game.targets.has(t.game.aim(40)):
				rate *= .6
			t.game.player.look(by*rate)
