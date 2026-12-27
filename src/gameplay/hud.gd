extends CanvasLayer

var labels := {}
var art := HudArt.new()
var learned := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	for id in ["hp","ap","ammo","caps","objective","prompt","notice","panel","waves","supplies"]:
		var label := Label.new()
		label.add_theme_font_override("font",HudArt.font())
		label.add_theme_color_override("font_color",HudArt.INK)
		label.add_theme_color_override("font_outline_color",HudArt.SHADOW)
		label.add_theme_constant_override("outline_size",4)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if id in ["objective","prompt","notice","panel","waves","supplies"]:
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if id == "panel":
			var style := StyleBoxFlat.new()
			style.bg_color = Color("100c07f2")
			style.border_color = Color("b77932")
			style.set_border_width_all(1)
			style.set_content_margin_all(20)
			label.add_theme_stylebox_override("normal",style)
		art.add_child(label)
		labels[id] = label

func put(id: String, text: String, at: Vector2, width: float, points: int, side := HORIZONTAL_ALIGNMENT_LEFT) -> float:
	var label: Label = labels[id]
	label.visible = not text.is_empty()
	label.text = text
	label.horizontal_alignment = side
	label.add_theme_font_size_override("font_size",points)
	var tall := HudArt.font().get_multiline_string_size(text,side,width,points).y if text else 0.0
	label.position = at.round()
	label.size = Vector2(width,tall)
	return tall

func _process(_delta: float) -> void:
	if get_tree().paused:
		var game = get_parent()
		if game.hud == self and is_instance_valid(game.car) and game.ticket != null:
			update_info(game)

func update_info(game) -> void:
	var size := get_viewport().get_visible_rect().size
	var compact := size.x<=760
	var mobile: bool = game.has_node("TouchControls") and game.get_node("TouchControls").enabled
	var edge := 14.0 if compact else 36.0
	var points := 14 if compact else 19
	var w := roundf(minf(260,(size.x-edge*2-20)*.5))
	var y := size.y-edge-50
	var driving: bool = game.car.driving
	var building: bool = game.yard.selected>=0
	var paused := get_tree().paused
	var modal: String = game.modal
	if paused:
		modal = "LONE STAR   /   PAUSED\n\nWASD Move      Mouse Look\nShift Sprint      Space Jump\nLMB Shoot      RMB Aim      R Reload\nE Interact      Tab Field Pad      N Atlas\n1–5 Weapons      B Build      F5 / F9 Save / Load\n\nESC  Resume"
		if mobile: modal = "LONE STAR   /   PAUSED\n\nMove with the stick. Drag to look.\nUse the action buttons to explore and fight."
	var clear := modal.is_empty()
	art.stats_visible = clear or not mobile
	learned = learned or game.pad.tab>=0
	art.left = Rect2(edge,y,w,50)
	art.right = Rect2(size.x-edge-w,y,0.0 if building else w,50)
	art.health = float(game.hp)/game.progress.max_hp()
	art.energy = float(game.car.hp)/game.car.max_hull() if driving else game.ap/100.0
	art.heading = -(game.car.rotation.y+PI if driving else game.player.rotation.y)
	art.goal = bearing(game) if clear else null
	art.tag = 48.0 if driving else 30.0
	art.foe = -1.0
	put("hp","HP %d" % game.hp,Vector2(edge,y-23),w,points)
	labels.hp.add_theme_color_override("font_color",Color("ff7960") if float(game.hp)/maxf(1.0,float(game.progress.max_hp()))<=0.25 else HudArt.INK)
	put("ap","" if building else ("HULL %d" % game.car.hp if driving else "AP %d" % game.ap),Vector2(size.x-edge-w,y-23),w,points,HORIZONTAL_ALIGNMENT_RIGHT)
	var count: String = "%d km/h" % roundi(game.car.linear_velocity.length()*3.6) if driving else "%s  %d/%d" % [game.weapon.name,game.rounds,game.bag.count(game.weapon.ammo_id)]
	var ammo_points := 20 if not compact else 16
	while ammo_points>12 and HudArt.font().get_string_size(count,HORIZONTAL_ALIGNMENT_LEFT,-1,ammo_points).x>w-10:
		ammo_points -= 1
	put("ammo","" if building else count,Vector2(size.x-edge-w,y+21),w-10,ammo_points,HORIZONTAL_ALIGNMENT_RIGHT)
	put("caps","%d CAPS" % game.bag.count("caps"),Vector2(edge,y-45),w,points)
	put("supplies","" if mobile or compact or not clear else "TAB Field Pad  ·  Food %d  ·  Water %d  ·  Junk %d" % [game.bag.count("food"),game.bag.count("water"),game.pad.junk.size()],Vector2(size.x*.25,size.y-edge-30),size.x*.5,points,HORIZONTAL_ALIGNMENT_CENTER)
	var headline := ""
	if clear and not driving and not game.yard.defense.active:
		headline = "LONE STAR  /  BETA\n"+objective(game)
		if not learned:
			headline += ("\nMove stick  ·  Drag to look  ·  Use" if mobile else "\nWASD Move  ·  E Interact  ·  TAB Field Pad")
	var head_height := put("objective",headline,Vector2(edge,20),minf(550,size.x-edge*2),points)
	var news: String = game.message if game.ttl and clear else ""
	put("notice",news,Vector2(edge,24+head_height),minf(550,size.x-edge*2),points)
	var status := ""
	if clear and game.yard.defense.active:
		var waves: Array = game.yard.defense.counts()
		status = "WEST %d  ·  SOUTH %d  ·  EAST %d" % [waves[1],waves[2],waves[0]]
	elif clear and game.corridor.active and driving:
		status = "CORRIDOR  ·  %.1f km from San Antone" % ((game.corridor.position.z-game.car.position.z)/1000.0)
	put("waves",status,Vector2(edge,18 if headline.is_empty() else 92),size.x-edge*2,points,HORIZONTAL_ALIGNMENT_CENTER)
	var action: String = game.yard.hint if building else game.focus()
	if action and not building and not mobile:
		action="E  "+action
	var wide := minf(620,size.x-edge*2)
	if mobile:
		put("prompt",action if clear else "",Vector2(edge,143),minf(wide,size.x*.5),points)
	else:
		put("prompt",action if clear else "",Vector2((size.x-wide)*.5,size.y*(.70 if building or driving else .61)),wide,points,HORIZONTAL_ALIGNMENT_CENTER)
	var mobile_talk: bool = mobile and not clear and game.get_node("TouchControls").mode=="talk" and not game.ticket.shopping
	if mobile_talk:
		var dialogue_lines := PackedStringArray()
		for line in modal.split("\n"):
			var clean: String = line.strip_edges()
			var token: String = clean.get_slice(" ",0)
			if not (token.is_valid_int() and clean.begins_with(token+"    ")): dialogue_lines.append(line)
		modal = "\n".join(dialogue_lines).strip_edges()
	var panel_width := minf(760.0,size.x-24.0)
	var panel_text_width := panel_width-42.0
	var panel_points := 20 if not compact else 15
	var panel_height := HudArt.font().get_multiline_string_size(modal,HORIZONTAL_ALIGNMENT_CENTER,panel_text_width,panel_points).y+46.0 if modal else 0.0
	while panel_points>11 and panel_height>size.y-(170 if mobile else 110):
		panel_points-=1
		panel_height=HudArt.font().get_multiline_string_size(modal,HORIZONTAL_ALIGNMENT_CENTER,panel_text_width,panel_points).y+46.0
	var panel: Label = labels.panel
	panel.visible=not clear
	panel.text=modal
	panel.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	panel.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	panel.add_theme_font_size_override("font_size",panel_points)
	var panel_y := maxf(12,(size.y-(150 if mobile else 0)-panel_height)*.5)
	if mobile_talk: panel_y=maxf(12,size.y-150-panel_height-12)
	panel.position=Vector2((size.x-panel_width)*.5,panel_y)
	panel.size=Vector2(panel_width,panel_height)
	art.sight = clear and not driving
	art.spread = game.armory.kick*110+(0.0 if game.armory.aiming else 3.0)
	art.climb = 0.0
	art.pulse = game.hit/9.0
	if mobile and not clear:
		for id in ["hp","ap","ammo","caps","supplies"]:
			labels[id].hide()
	art.queue_redraw()

func objective(game) -> String:
	match game.ticket.quest.stage:
		"available": return "OBJECTIVE  ·  Talk to Ticket"
		"inspect": return "OBJECTIVE  ·  Read No. 6's maintenance tag"
		"report": return "OBJECTIVE  ·  Report to Ticket"
	return "POWER AGREED  ·  Explore or prepare the yard"

func bearing(game):
	var stage: String = game.ticket.quest.stage
	if stage not in ["available","inspect","report"] or game.corridor.active:
		return null
	var there: Node3D = game.get_parent().get_node("Locomotive6" if stage=="inspect" else "Ticket")
	var way: Vector3 = there.global_position-game.player.global_position
	return atan2(way.x,-way.z)
