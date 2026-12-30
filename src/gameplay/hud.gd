extends CanvasLayer

var labels := {}
var art := HudArt.new()
var screen := PadScreen.new()
var learned := false
var hosted := false
var printed := {}
var drawn := []
var hostile := false
var orientation := 0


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
	# Preserve glyph metrics and theme overrides until a label actually changes.
	var stamp := [text,width,points,side]
	if printed.get(id)!=stamp:
		printed[id] = stamp
		text = Thumbs.plain(text).replace("   ·   ","\n")
		label.visible = not text.is_empty()
		# A new wrapping label must know its width before the first text run.
		label.size.x = width
		label.horizontal_alignment = side
		label.add_theme_font_size_override("font_size",points)
		label.text = text
		var face := label.get_theme_font("font")
		var tall := face.get_multiline_string_size(text,side,width,points).y if text else 0.0
		label.size = Vector2(width,tall)
		if art.field:
			art.queue_redraw()
	label.position = at.round()
	return label.size.y if text else 0.0


func update_info(game) -> void:
	var size := get_viewport().get_visible_rect().size
	var compact := size.x<=760
	# Readouts keep their share of a taller window.
	var unit := 1.0 if compact else clampf(size.y/720,.8,3)
	if hosted:
		unit = minf(unit,size.x/1280)
		if not art.field:
			art.field = load("res://beta/field_readout.gd").new(self)
		orientation = mini(600,orientation+1)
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
	art.goal = bearing(game)
	art.unit = unit
	art.threats = threats(game)
	var hurt: bool = game.hp<game.progress.max_hp() and game.hp>0
	var food: int = game.bag.count("food")
	var supply := ("H) Eat %d" % food if food else "No food") if hurt and clear else ""
	var held: int = game.armory.view.unseated()
	var count: String = "%s   %d km/h" % [game.car.gear_text(),roundi(absf(game.car.pace())*3.6)] if driving else "%d/%d" % [game.rounds-held,game.bag.count(game.weapon.ammo_id)+held]
	if art.field:
		art.field.update(size,game,count,supply if not driving else "",unit)
	else:
		put("hp","HP %d" % game.hp,Vector2(edge+9*unit,y-6*unit),w*.58,roundi(16*unit))
		put("caps","%d caps" % game.bag.count("caps"),Vector2(edge+w*.58,y-6*unit),w*.42-4*unit,roundi(14*unit),HORIZONTAL_ALIGNMENT_RIGHT)
		put("supplies",supply,Vector2(edge,y-26*unit),w,roundi(14*unit))
		put("ap","" if building else ("Hull %d" % game.car.hp if driving else "AP %d" % game.ap),Vector2(size.x-edge-w,y-6*unit),w-9*unit,roundi(16*unit),HORIZONTAL_ALIGNMENT_RIGHT)
		put("ammo","" if building else count,Vector2(size.x-edge-w,y+42*unit),w-10*unit,roundi(24*unit),HORIZONTAL_ALIGNMENT_RIGHT)
		put("weapon","" if building or driving else game.weapon.name,Vector2(size.x-edge-w,y-26*unit),w-4*unit,roundi(14*unit),HORIZONTAL_ALIGNMENT_RIGHT)
	# Notices top left, target or alert top centre, actions below the reticle.
	var news: String = game.message if game.ttl and clear else ""
	if news.is_empty() and clear and not learned and not game.front and game.armory.can_aim() and not game.armory.aiming:
		if not hosted:
			news = "Tab) Field Pad\nEsc) Controls"
		elif orientation<600 and not game.yard.defense.active:
			news = "Tab  Field Pad    F1  Travel"
	if news.is_empty() and clear and game.front and not game.armory.aiming:
		news = game.front.hint()
	if art.field:
		var shift: float = art.field.lanes(game.yard.defense if clear and not game.director.acting else null)
		art.field.notify("notice",news,Vector2(36,25+shift)*unit,410*unit,roundi(art.field.notice_points()*unit))
	else:
		put("notice",news,Vector2(edge,(24 if compact else 40)*unit),minf(420*unit,size.x-edge*2),points)
	var target = null if not clear or building else game.car.guns.mark if driving else game.aim(40)
	art.drive = [game.car.boost.meter,game.car.boost.on,maxf(game.car.guns.heat.roof_mount,game.car.guns.heat.hood_mount),game.car.guns.jammed.roof_mount,1-game.car.lob.wait/TruckLob.EVERY] if driving else []
	var alert := status(game) if clear and not (target and game.targets.has(target)) else ""
	art.foe = -1.0
	art.heat = float(art.drive[2]) if driving and not art.drive.is_empty() else -1.0
	if alert.is_empty() and target and game.targets.has(target):
		var record: Dictionary = game.enemies[target.get_meta("enemy")]
		alert = record.name
		art.foe = float(target.get_meta("hp"))/record.max_hp
	# A target reads in red between the brackets; assault status stays above the view.
	var low: bool = art.foe>=0 and not compact
	if hostile!=(art.foe>=0):
		hostile = art.foe>=0
		if not art.field:
			labels.status.add_theme_color_override("font_color",HudArt.ALARM if hostile else HudArt.INK)
	# Aimed, the weapon covers the lower middle, so the target reads from the top.
	art.foe_top = 14*unit if game.armory.view.aim>.5 and game.armory.sighted() else y
	if art.field:
		art.field.tint("status",art.field.DANGER if hostile else art.field.LIGHT)
		art.field.notify("status",alert,Vector2(size.x*.5-157*unit,25*unit),314*unit,roundi((29 if art.field.small else 21)*unit),true)
	else:
		put("status",alert,Vector2(size.x*.5-150*unit,art.foe_top+40*unit if low else ((30.0 if news.is_empty() else 70.0) if compact else 40*unit)),300*unit,points,HORIZONTAL_ALIGNMENT_CENTER)
		if compact:
			art.foe = -1.0
	var action: String = game.yard.hint if building else game.yard.focus()
	if not action and not building and not driving:
		action = game.focus()
	if driving:
		action = drive_hint(game)
	elif action and not building:
		action = "E) "+action
	var wide := minf(620*unit,size.x-edge*2)
	var deep := put("prompt",action if clear else "",Vector2((size.x-wide)*.5,size.y*((.54 if size.y>size.x else .74) if building else .7 if driving else .6)),wide,points,HORIZONTAL_ALIGNMENT_CENTER)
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
	# The canvas retains the gauges. Idle frames need no fresh tick polygons.
	var state := [art.left,art.right,art.health,art.energy,art.heading,art.goal,art.unit,art.threats,art.drive,
		art.foe,art.foe_top,art.heat,art.sight,art.spread,art.climb,art.pulse,art.mark]
	if drawn!=state:
		drawn = state
		art.queue_redraw()


# The controls show while the truck is new to the driver or standing still, then clear the road.
func drive_hint(game) -> String:
	if game.car.hp==0:
		return "Hull wrecked   ·   E) Get out and repair"
	if art.field or Front.touch or absf(game.car.pace())>2:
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
		if art.field:
			return ""
		var count: Array = game.yard.defense.counts()
		return "WEST %d  SOUTH %d  EAST %d" % [count[1],count[2],count[0]]
	if game.corridor.active and not game.director.acting and not Thumbs.in_yard(game):
		var at: Vector3 = game.car.position if game.car.driving else game.player.position
		return "San Antonio  %.1f km" % ((game.corridor.position.z-at.z)/1000.0)
	return ""


func bearing(game):
	var spots: Array = game.story.goals()
	if spots.is_empty():
		return null
	var from: Vector3 = game.car.global_position if game.car.driving else game.player.global_position
	spots.sort_custom(func(a,b): return a.distance_squared_to(from)<b.distance_squared_to(from))
	return atan2(spots[0].x-from.x,-(spots[0].z-from.z))
