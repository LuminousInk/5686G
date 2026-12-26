extends CanvasLayer

var labels := {}
var art := HudArt.new()
var screen := PadScreen.new()
var learned := false


func _ready() -> void:
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	for id in ["hp","ap","ammo","prompt","notice","status"]:
		var label := Label.new()
		label.add_theme_font_override("font",HudArt.font())
		label.add_theme_color_override("font_color",HudArt.INK)
		label.add_theme_color_override("font_outline_color",HudArt.SHADOW)
		label.add_theme_constant_override("outline_size",4)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if id in ["prompt","notice","status"]:
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		art.add_child(label)
		labels[id] = label
	screen.game = get_parent()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(screen)


func put(id: String, text: String, at: Vector2, width: float, points: int, side := HORIZONTAL_ALIGNMENT_LEFT) -> float:
	var label: Label = labels[id]
	label.visible = not text.is_empty()
	# Two facts in one notice read as two lines.
	text = text.replace("   ·   ","\n")
	label.text = text
	label.horizontal_alignment = side
	label.add_theme_font_size_override("font_size",points)
	var tall := HudArt.font().get_multiline_string_size(text,side,width,points).y if text else 0.0
	label.position = at.round()
	label.size = Vector2(width,tall)
	return tall


func update_info(game) -> void:
	var size := get_viewport().get_visible_rect().size
	var compact := size.x<=760
	var edge := 14.0 if compact else 36.0
	var points := 15 if compact else 19
	var w := roundf(minf(260,(size.x-edge*2-20)*.5))
	var y := size.y-edge-50
	var driving: bool = game.car.driving
	var building: bool = game.yard.selected>=0
	var clear: bool = game.modal.is_empty()
	learned = learned or game.pad.tab>=0
	art.left = Rect2(edge,y,w,50)
	art.right = Rect2(size.x-edge-w,y,0.0 if building else w,50)
	art.health = float(game.hp)/game.progress.max_hp()
	art.energy = float(game.car.hp)/game.car.max_hull() if driving else game.ap/100.0
	art.heading = -(game.car.rotation.y+PI if driving else game.player.rotation.y)
	art.goal = bearing(game)
	art.tag = 48.0 if driving else 30.0
	put("hp","HP",Vector2(edge,y-6),28,18)
	put("ap","" if building else ("HULL" if driving else "AP"),Vector2(size.x-edge-48,y-6),48,18,HORIZONTAL_ALIGNMENT_RIGHT)
	var count: String = "%d km/h" % roundi(game.car.linear_velocity.length()*3.6) if driving else "%d/%d" % [game.rounds,game.bag.count(game.weapon.ammo_id)]
	put("ammo","" if building else count,Vector2(size.x-edge-w,y+21),w-10,24,HORIZONTAL_ALIGNMENT_RIGHT)
	# Notices top left, target or alert top centre, actions below the reticle.
	var news: String = game.message if game.ttl and clear else ""
	if news.is_empty() and clear and not learned and game.armory.can_aim() and not game.armory.aiming:
		news = "Tab) Field Pad\nEsc) Controls"
	put("notice",news,Vector2(edge,24),minf(420,size.x-edge*2),points)
	var target = game.aim(40) if clear and not driving and not building else null
	var alert := status(game) if clear else ""
	art.foe = -1.0
	if alert.is_empty() and target and game.targets.has(target):
		var record: Dictionary = game.enemies[target.get_meta("enemy")]
		alert = record.name
		art.foe = float(target.get_meta("hp"))/record.max_hp
	put("status",alert,Vector2(size.x*.5-150,30 if not compact or news.is_empty() else 70),300,points,HORIZONTAL_ALIGNMENT_CENTER)
	if compact and news and art.foe>=0:
		art.foe = -1.0
		labels.status.hide()
	var action: String = game.yard.hint if building else game.focus()
	if action and not building:
		action = "E) "+action
	var wide := minf(620,size.x-edge*2)
	put("prompt",action if clear else "",Vector2((size.x-wide)*.5,size.y*(.74 if building or driving else .6)),wide,points,HORIZONTAL_ALIGNMENT_CENTER)
	art.sight = clear and not driving
	art.spread = game.armory.kick*110+(0.0 if game.armory.aiming else 3.0)
	# The next shot leaves where recoil points it. Show that honestly.
	var lens := tan(deg_to_rad(game.player.camera.fov*.5))
	art.climb = tan(game.armory.kick*.22)/lens*size.y*.5
	art.pulse = game.hit/9.0
	art.queue_redraw()


func status(game) -> String:
	if game.corridor.active:
		return "San Antonio  %.1f km" % ((game.corridor.position.z-game.car.position.z)/1000.0)
	if game.yard.defense.active:
		var count: Array = game.yard.defense.counts()
		return "West %d   South %d   East %d" % [count[1],count[2],count[0]]
	return ""


func bearing(game):
	var stage: String = game.ticket.quest.stage
	if stage not in ["available","inspect","report"] or game.corridor.active:
		return null
	var there: Node3D = game.get_parent().get_node("Locomotive6" if stage=="inspect" else "Ticket")
	var way: Vector3 = there.global_position-(game.car.global_position if game.car.driving else game.player.global_position)
	return atan2(way.x,-way.z)
