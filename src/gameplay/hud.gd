extends CanvasLayer

var labels := {}
var art := HudArt.new()
var screen := PadScreen.new()
var learned := false
# What each line and the glass last showed. Nothing is laid out or drawn again until it differs.
var shown := {}
var drawn := []
# Answers that need the world searched: refreshed a few times a second, in turn.
var beat := 0
var target = null
var action := ""
var goal = null
var near := []


func _ready() -> void:
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	for id in ["hp","caps","supplies","ap","ammo","weapon","prompt","notice","status"]:
		var label := Label.new()
		label.add_theme_font_override("font",HudArt.font())
		label.add_theme_color_override("font_color",HudArt.INK)
		label.add_theme_color_override("font_outline_color",HudArt.SHADOW)
		label.add_theme_constant_override("outline_size",7)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if id in ["prompt","notice","status"]:
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		art.add_child(label)
		labels[id] = label
	labels["foe"] = labels.status
	screen.game = get_parent()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(screen)


func put(id: String, text: String, at: Vector2, width: float, points: int, side := HORIZONTAL_ALIGNMENT_LEFT) -> float:
	var label: Label = labels[id]
	var ask := [text,at,width,points,side,Front.touch]
	var last: Array = shown.get(id,[])
	if last and last[0]==ask:
		return last[1]
	text = Thumbs.plain(text)
	label.visible = not text.is_empty()
	# Two facts in one notice read as two lines.
	text = text.replace("   ·   ","\n")
	label.text = text
	label.horizontal_alignment = side
	label.add_theme_font_size_override("font_size",points)
	var tall := HudArt.font().get_multiline_string_size(text,side,width,points).y if text else 0.0
	label.position = at.round()
	label.size = Vector2(width,tall)
	shown[id] = [ask,tall]
	return tall


func tick(game) -> void:
	beat += 1
	update_info(game,beat%6)


# `turn` picks which of the slow questions to ask again. Left out, all of them are.
func search(game, turn: int) -> void:
	var driving: bool = game.car.driving
	if turn<0 or turn==0:
		goal = bearing(game)
		near = threats(game)
	if turn<0 or turn%3==1:
		target = null if driving else game.aim(40)
	if turn<0 or turn==2 or turn==5:
		action = game.yard.focus()
		if action.is_empty():
			action = game.focus()


func update_info(game, turn := -1) -> void:
	search(game,turn)
	var size := get_viewport().get_visible_rect().size
	var compact := size.x<=760
	# Readouts keep their share of a taller window.
	var unit := 1.0 if compact else clampf(size.y/720,.8,3)
	var edge := 14.0 if compact else roundf(52*unit)
	var points := 15 if compact else roundi(19*unit)
	var w := roundf(minf(256*unit,(size.x-edge*2-20)*.5))
	var y := roundf(size.y-(edge*.55 if not compact else edge)-84*unit)
	var driving: bool = game.car.driving
	var building: bool = game.yard.selected>=0
	var clear: bool = game.modal.is_empty()
	learned = learned or game.pad.tab>=0
	art.left = Rect2(edge,y,w,84*unit)
	art.right = Rect2(size.x-edge-w,y,0.0 if building else w,84*unit)
	art.health = float(game.hp)/game.progress.max_hp()
	art.energy = float(game.car.hp)/game.car.max_hull() if driving else game.ap/100.0
	art.heading = -(game.car.rotation.y+PI if driving else game.player.rotation.y)
	art.goal = goal
	art.unit = unit
	art.threats = near
	put("hp","HP %d" % game.hp,Vector2(edge+9*unit,y-6*unit),w*.58,roundi(16*unit))
	put("caps","%d caps" % game.bag.count("caps"),Vector2(edge+w*.58,y-6*unit),w*.42-4*unit,roundi(14*unit),HORIZONTAL_ALIGNMENT_RIGHT)
	var hurt: bool = game.hp<game.progress.max_hp() and game.hp>0
	var food: int = game.bag.count("food")
	put("supplies",("H) Eat %d" % food if food else "No food") if hurt and clear else "",Vector2(edge,y-26*unit),w,roundi(14*unit))
	put("ap","" if building else ("Hull %d" % game.car.hp if driving else "AP %d" % game.ap),Vector2(size.x-edge-w,y-6*unit),w-9*unit,roundi(16*unit),HORIZONTAL_ALIGNMENT_RIGHT)
	var held: int = game.armory.view.unseated()
	var count: String = "%s   %d km/h" % [game.car.gear_text(),roundi(absf(game.car.pace())*3.6)] if driving else "%d/%d" % [game.rounds-held,game.bag.count(game.weapon.ammo_id)+held]
	put("ammo","" if building else count,Vector2(size.x-edge-w,y+42*unit),w-10*unit,roundi(24*unit),HORIZONTAL_ALIGNMENT_RIGHT)
	put("weapon","" if building or driving else game.weapon.name,Vector2(size.x-edge-w,y-26*unit),w-4*unit,roundi(14*unit),HORIZONTAL_ALIGNMENT_RIGHT)
	# Notices top left, target or alert top centre, actions below the reticle.
	var news: String = game.message if game.ttl and clear else ""
	if news.is_empty() and clear and not learned and not game.front and game.armory.can_aim() and not game.armory.aiming:
		news = "Tab) Field Pad\nEsc) Controls"
	if news.is_empty() and clear and game.front and not game.armory.aiming:
		news = game.front.hint()
	var notice_at := Vector2(edge,(24 if compact else 40)*unit)
	var notice_wide := minf(420*unit,size.x-edge*2)
	var seen = null if not clear or building else game.car.guns.mark if driving else target
	if not is_instance_valid(seen):
		seen = null
	art.drive = [game.car.boost.meter,game.car.boost.on,maxf(game.car.guns.heat.roof_mount,game.car.guns.heat.hood_mount),game.car.guns.jammed.roof_mount,1-game.car.lob.wait/TruckLob.EVERY] if driving else []
	var alert := status(game) if clear and not (seen and game.targets.has(seen)) else ""
	art.foe = -1.0
	art.heat = float(art.drive[2]) if driving and not art.drive.is_empty() else -1.0
	if alert.is_empty() and seen and game.targets.has(seen):
		var record: Dictionary = game.enemies[seen.get_meta("enemy")]
		alert = record.name
		art.foe = float(seen.get_meta("hp"))/record.max_hp
	# A target reads in red between the brackets; assault status stays above the view.
	var low: bool = art.foe>=0 and not compact
	var ink := HudArt.ALARM if art.foe>=0 else HudArt.INK
	if labels.status.get_theme_color("font_color")!=ink:
		labels.status.add_theme_color_override("font_color",ink)
	# Aimed, the weapon covers the lower middle, so the target reads from the top.
	art.foe_top = 14*unit if game.armory.view.aim>.5 and game.armory.sighted() else y
	var status_y: float = art.foe_top+40*unit if low else ((30.0 if news.is_empty() else 70.0) if compact else 40*unit)
	var short_notice := walk_notice_rect(game,size,news,points)
	if short_notice.has_area():
		notice_at = short_notice.position
		notice_wide = short_notice.size.x
	elif not compact:
		# A tablet or an unfolded phone is narrow for its height, so its top
		# buttons reach into the notice and the line in the middle.
		var buttons := top_buttons(game,size)
		if buttons.has_area():
			notice_wide = minf(notice_wide,buttons.position.x-10*unit-edge)
		if alert and status_y<size.y*.5:
			var half := HudArt.font().get_string_size(alert,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x*.5+10*unit
			notice_wide = minf(notice_wide,size.x*.5-half-edge)
			if size.x*.5+half>buttons.position.x and status_y<buttons.end.y:
				status_y = buttons.end.y+8*unit
				if low:
					art.foe_top = status_y-40*unit
	put("notice",news,notice_at,maxf(notice_wide,120*unit),points)
	put("status",alert,Vector2(size.x*.5-150*unit,status_y),300*unit,points,HORIZONTAL_ALIGNMENT_CENTER)
	if compact:
		art.foe = -1.0
	var line: String = game.yard.hint if building else action
	if driving:
		line = drive_hint(game)
	elif line and not building:
		line = "E) "+line
	var wide := minf(620*unit,size.x-edge*2)
	if building and clear and game.yard.bar.short_landscape():
		# Keep the hint above the compact bar and left of the top touch pads.
		var bar = game.yard.bar
		bar.place()
		wide = minf(wide,bar.short_prompt_width())
		var deep := put("prompt",line,Vector2(bar.box.position.x,0.),wide,points,HORIZONTAL_ALIGNMENT_CENTER)
		labels.prompt.position.y = roundf(maxf(2.,bar.box.position.y-6.-deep))
	else:
		var deep := put("prompt",line if clear else "",Vector2((size.x-wide)*.5,size.y*((.54 if size.y>size.x else .74) if building else .7 if driving else .6)),wide,points,HORIZONTAL_ALIGNMENT_CENTER)
		# Building, the last line stops short of the bar however many lines there are.
		if building and clear and size.x>=size.y:
			game.yard.bar.place()
			labels.prompt.position.y = roundf(game.yard.bar.box.position.y-20*unit-deep)
	# Aimed, the irons do the pointing.
	art.sight = clear and (game.car.guns.armed() if driving else game.armory.view.aim<.55 or not game.armory.sighted())
	art.spread = game.car.guns.kick*9+5 if driving else 3+tan(game.armory.spread())/tan(deg_to_rad(game.player.camera.fov*.5))*size.y*.5
	# The next shot leaves where recoil points it. Show that honestly.
	var lens := tan(deg_to_rad(game.player.camera.fov*.5))
	art.climb = tan(game.armory.kick*.22)/lens*size.y*.5
	art.pulse = game.hit/9.0 if driving else game.armory.mark_left/.26
	art.mark = "" if driving else game.armory.mark
	art.wounds = game.shake.wounds.map(func(row): return Vector2(row.way,snappedf(clampf(row.left/.9,0,1),.05)))
	var now := [art.left,art.right,art.health,art.energy,snappedf(art.heading,.002),art.goal,art.sight,snappedf(art.spread,.5),snappedf(art.climb,.5),
		art.pulse,art.mark,art.foe,art.foe_top,art.threats,art.drive,art.size,art.wounds]
	if now!=drawn:
		drawn = now
		art.queue_redraw()


# What the buttons along the top edge cover, their full touch targets included.
func top_buttons(game, size: Vector2) -> Rect2:
	var row := Rect2()
	if not Front.touch or not game.front or not is_instance_valid(game.front.thumbs):
		return row
	var thumbs = game.front.thumbs
	if not thumbs.is_visible_in_tree() or thumbs.mode not in ["walk","drive"]:
		return row
	var to_local: Transform2D = art.get_global_transform_with_canvas().affine_inverse()*thumbs.get_global_transform_with_canvas()
	for pad in thumbs.pads:
		var radius: float = pad.r*1.18
		var hit: Rect2 = to_local*Rect2(pad.at-Vector2.ONE*radius,Vector2.ONE*radius*2.)
		if hit.get_center().y<size.y*.2 and hit.position.x>size.x*.3:
			row = row.merge(hit) if row.has_area() else hit
	return row


# Preserve the current top status row and every actual touch hit target.
# Only long top notices that really meet the walk controls are reflowed.
func walk_notice_rect(game, size: Vector2, text: String, points: int) -> Rect2:
	if not Front.touch or not short_walk_notice_size(size) or text.is_empty() or not game.front or not is_instance_valid(game.front.thumbs):
		return Rect2()
	var thumbs = game.front.thumbs
	if not thumbs.is_visible_in_tree() or thumbs.mode!="walk":
		return Rect2()
	var hits: Array[Rect2] = []
	var to_local: Transform2D = art.get_global_transform_with_canvas().affine_inverse()*thumbs.get_global_transform_with_canvas()
	for pad in thumbs.pads:
		var radius: float = pad.r*1.18
		hits.append(to_local*Rect2(pad.at-Vector2.ONE*radius,Vector2.ONE*radius*2.))
	return short_walk_notice_rect(size,Thumbs.plain(text).replace("   ·   ","\n"),points,HudArt.font(),hits)


static func short_walk_notice_size(size: Vector2) -> bool:
	return size.x>=480. and size.x<=760. and size.y>=320. and size.y<=429. and size.x>=size.y


# Uses full existing glyph metrics. Return empty for a short notice that
# already fits, or if no complete same-size reflow fits above status.
static func short_walk_notice_rect(size: Vector2, text: String, points: int, face: Font, hits: Array[Rect2]) -> Rect2:
	if not short_walk_notice_size(size) or text.is_empty() or not face:
		return Rect2()
	var edge := 14.
	var outline := 7.
	var original_wide := minf(420.,size.x-edge*2.)
	var glyph_width := 0.
	for line in text.split("\n"):
		glyph_width = maxf(glyph_width,minf(original_wide,face.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x))
	var original_height := face.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,original_wide,points).y
	var original := Rect2(edge,24.,glyph_width,original_height).grow(outline)
	if not hits.any(func(hit: Rect2):return hit.intersects(original)):
		return Rect2()
	var right := size.x-edge
	var top_strip := Rect2(0.,0.,size.x,70.)
	for hit in hits:
		if hit.intersects(top_strip):
			right = minf(right,hit.position.x-outline-2.)
	var width := floorf(minf(original_wide,right-edge))
	if width<128.:
		return Rect2()
	var tall := ceilf(face.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,width,points).y)
	var candidate := Rect2(edge,8.,width,tall)
	var footprint := candidate.grow(outline)
	if not top_strip.encloses(footprint) or hits.any(func(hit: Rect2):return hit.intersects(footprint)):
		return Rect2()
	return candidate


# The controls show while the truck is new to the driver or standing still, then clear the road.
func drive_hint(game) -> String:
	if game.car.hp==0:
		return "Hull wrecked   ·   E) Get out and repair"
	if Front.touch or absf(game.car.pace())>2:
		return ""
	return "Shift) Boost    Left click) Guns    Right click) Bomb    Space) Handbrake    C) Camera    F) Lamps    E) Exit"


# Hostiles close enough to hear show as red marks on the compass.
func threats(game) -> Array:
	var found := []
	if game.car.driving:
		return found
	for body in game.targets:
		if is_instance_valid(body) and body!=game.dummy and body.position.distance_to(game.player.position)<32:
			var way: Vector3 = body.global_position-game.player.global_position
			found.append(atan2(way.x,-way.z))
	return found


func status(game) -> String:
	if game.yard.defense.active and not game.director.acting:
		var count: Array = game.yard.defense.counts()
		return "WEST %d  SOUTH %d  EAST %d" % [count[1],count[2],count[0]]
	if game.corridor.active and not game.director.acting and not Thumbs.in_yard(game):
		var at: Vector3 = game.car.position if game.car.driving else game.player.position
		return "San Antonio  %.1f km" % ((game.corridor.position.z-at.z)/1000.0)
	return ""


# A current tracked side objective may take priority over *automatic* convoy
# guidance only when Story resolves it to an actual finite world goal.
func has_live_side_goal(game) -> bool:
	if game.yard.defense.active or game.director.fighting:
		return false
	var tracked: String = game.story.tracked
	if tracked.is_empty() or tracked=="act1_timetable" or not game.story.trackable(tracked):
		return false
	for spot in game.story.goals():
		if spot is Vector3 and spot.is_finite():
			return true
	return false


func bearing(game):
	var from: Vector3 = game.car.global_position if game.car.driving else game.player.global_position
	# The on-foot expedition marker is hidden while driving. Keep the same
	# selected destination on the existing compass, without changing either tracker.
	if game.car.driving and game.watch!=null and not game.yard.defense.active and not game.director.fighting and WristPad.Prefs.options.guidance:
		var convoy: ConvoyState = game.convoy
		if convoy.active() and convoy.day>1 and not convoy.visited and convoy.route in ConvoyState.CREW and (convoy.tracked==convoy.route or (convoy.tracked.is_empty() and not has_live_side_goal(game))):
			var destination: Vector3 = game.watch.destination()
			if destination.is_finite():
				return atan2(destination.x-from.x,-(destination.z-from.z))
	var spots: Array = game.story.goals()
	if spots.is_empty():
		return null
	spots.sort_custom(func(a,b): return a.distance_squared_to(from)<b.distance_squared_to(from))
	return atan2(spots[0].x-from.x,-(spots[0].z-from.z))
