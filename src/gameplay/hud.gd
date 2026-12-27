extends CanvasLayer

# Reads the session and places words. HudArt draws everything that is not text.
var labels := {}
var art := HudArt.new()
var screen := PadScreen.new()
var learned := false


func _ready() -> void:
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	for id in ["hp","caps","supplies","ap","ammo","weapon","prompt","notice","status","foe"]:
		var label := Label.new()
		label.add_theme_font_override("font",HudArt.font())
		label.add_theme_color_override("font_color",HudArt.GAUGE if id in ["hp","ammo","caps"] else HudArt.INK)
		label.add_theme_color_override("font_outline_color",HudArt.SHADOW)
		label.add_theme_constant_override("outline_size",6)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if id in ["prompt","notice","status"]:
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		art.add_child(label)
		labels[id] = label
	screen.game = get_parent()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(screen)


func put(id: String, text: String, at: Vector2, width: float, points: float, side := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var label: Label = labels[id]
	label.visible = not text.is_empty()
	# Two facts in one notice read as two lines.
	label.text = text.replace("   ·   ","\n") if id=="notice" else text
	label.horizontal_alignment = side
	label.add_theme_font_size_override("font_size",roundi(points))
	label.position = at.round()
	label.size = Vector2(width,0)


func update_info(game) -> void:
	var size := get_viewport().get_visible_rect().size
	var unit := clampf(minf(size.y/720,size.x/900),.6,3)
	var driving: bool = game.car.driving
	var building: bool = game.yard.selected>=0
	var clear: bool = game.modal.is_empty()
	var low := size.y-57*unit
	var wide := minf(200*unit,(size.x-60*unit)*.5)
	var far := size.x-20*unit-wide
	learned = learned or game.pad.tab>=0
	art.unit = unit
	art.driving = driving
	art.health = float(game.hp)/game.progress.max_hp()
	art.energy = float(game.car.hp)/game.car.max_hull() if driving else game.ap/100.0
	var seen: Vector3 = game.car.feel.line()[1] if driving else -game.player.global_basis.z
	art.heading = atan2(seen.x,-seen.z)
	art.marks = compass(game)
	put("hp","HP  %d" % game.hp,Vector2(20*unit,low+13*unit),wide,17*unit)
	put("caps","%d caps" % game.bag.count("caps"),Vector2(20*unit,low+13*unit),wide,17*unit,HORIZONTAL_ALIGNMENT_RIGHT)
	var hurt: bool = game.hp<game.progress.max_hp() and game.hp>0
	var food: int = game.bag.count("food")
	put("supplies",("[H]  Eat   %d food" % food if food else "No food") if hurt and clear else "",Vector2(20*unit,low-30*unit),wide,15*unit)
	put("ap","Hull  %d" % game.car.hp if driving else "AP  %d" % game.ap,Vector2(far,low+13*unit),wide,17*unit)
	gun(game,driving,building,Vector2(far,low),wide,unit)
	var news: String = game.message if game.ttl and clear else ""
	if news.is_empty() and clear and not learned and game.armory.can_aim() and not game.armory.aiming:
		news = "[Tab]  Field Pad"
	put("notice",news,Vector2(20*unit,64*unit),380*unit,17*unit)
	target(game,clear and not building,size,unit)
	put("status",status(game) if clear else "",Vector2(size.x*.5-220*unit,64*unit if art.foe<0 else 116*unit),440*unit,15*unit,HORIZONTAL_ALIGNMENT_CENTER)
	var action: String = game.yard.hint if building else game.focus()
	if action and not building:
		action = "[E]  "+action
	var room := minf(620*unit,size.x-28*unit)
	# Actions sit just under the reticle; the truck and the build ghost need that space.
	put("prompt",action if clear else "",Vector2((size.x-room)*.5,size.y-38*unit if driving else size.y*(.76 if building else .5)+(0.0 if building else 46*unit)),room,(15 if driving else 17)*unit,HORIZONTAL_ALIGNMENT_CENTER)
	aim_marks(game,clear and not building,size)
	art.queue_redraw()


# The corner opposite health: magazine and reserve on foot, speed and roof gun in the truck.
func gun(game, driving: bool, building: bool, at: Vector2, wide: float, unit: float) -> void:
	art.heat = -1
	art.jammed = false
	if building:
		put("ammo","",at,wide,1)
		put("weapon","",at,wide,1)
		return
	if driving:
		put("ammo","%d km/h" % roundi(game.car.linear_velocity.length()*3.6),at+Vector2(0,9*unit),wide,23*unit,HORIZONTAL_ALIGNMENT_RIGHT)
		var roof: String = game.car.mounts.roof_mount
		var gunner = game.car.gunner
		art.heat = gunner.heat if roof else -1.0
		art.jammed = gunner.jammed
		put("weapon","" if not roof else "OVERHEATED" if gunner.jammed else "%s  %d" % [PadPages.label(roof),game.bag.count("ammo")],at-Vector2(0,56*unit),wide,16*unit,HORIZONTAL_ALIGNMENT_RIGHT)
		return
	var held: int = game.armory.view.unseated()
	put("ammo","%d / %d" % [game.rounds-held,game.bag.count(game.weapon.ammo_id)+held],at+Vector2(0,9*unit),wide,23*unit,HORIZONTAL_ALIGNMENT_RIGHT)
	put("weapon",game.weapon.name,at-Vector2(0,30*unit),wide,16*unit,HORIZONTAL_ALIGNMENT_RIGHT)


# Name and health of whoever is under the reticle.
func target(game, shown: bool, size: Vector2, unit: float) -> void:
	art.foe = -1
	var body = null
	if shown:
		body = game.car.gunner.victim() if game.car.driving else game.aim(60)
	var title := ""
	if body and game.targets.has(body):
		var record: Dictionary = game.enemies[body.get_meta("enemy")]
		title = record.name
		art.foe = clampf(float(body.get_meta("hp"))/record.max_hp,0,1)
	put("foe",title,Vector2(size.x*.5-150*unit,76*unit),300*unit,17*unit,HORIZONTAL_ALIGNMENT_CENTER)


func aim_marks(game, shown: bool, size: Vector2) -> void:
	var arm = game.armory
	var driving: bool = game.car.driving
	# In the sights, the sights do the pointing.
	art.sight = shown and game.hp>0 and (game.car.mounts.roof_mount!="" if driving else arm.view.aim<.6)
	var lens := tan(deg_to_rad(game.player.camera.fov*.5))
	art.spread = 3+tan(arm.spread())/lens*size.y*.5
	# The next shot leaves where recoil points it. Show that honestly.
	art.climb = 0.0 if driving else tan(arm.kick*.22)/lens*size.y*.5
	art.barrel = game.car.gunner.on_screen() if driving and art.sight else Vector2.INF
	art.mark = arm.mark
	art.mark_left = arm.mark_left


func compass(game) -> Array:
	var rows := []
	var eye: Vector3 = game.car.global_position if game.car.driving else game.player.global_position
	var add := func(at: Vector3, kind: String, reach: float):
		var way := at-eye
		way.y = 0
		if way.length()<reach and way.length()>1:
			rows.append([atan2(way.x,-way.z),kind,way.length()])
	for entry in game.corridor.plan.sectors:
		add.call(Vector3(entry.xz[0],0,entry.xz[1]),"place" if entry.id in game.progress.beacons else "unknown",3000.0)
	if not game.car.driving:
		add.call(game.car.global_position,"truck",400.0)
	for body in game.targets:
		if is_instance_valid(body) and body!=game.dummy:
			add.call(body.global_position,"foe",36.0)
	if game.story.caption:
		add.call(game.story.marker.global_position,"goal",INF)
	var stage: String = game.ticket.quest.stage
	if not game.story.caption and stage in ["available","inspect","report"]:
		add.call(game.get_parent().get_node("Locomotive6" if stage=="inspect" else "Ticket").global_position,"goal",INF)
	return rows


func status(game) -> String:
	if game.yard.defense.active:
		var count: Array = game.yard.defense.counts()
		return "WEST  %d     SOUTH  %d     EAST  %d" % [count[1],count[2],count[0]]
	if game.story.prompt:
		return game.story.prompt
	if game.story.current:
		return "Day %d    /    %s"%[game.story.day,game.story.goal(game.story.current)]
	if game.corridor.active and game.car.driving:
		return "San Antone  %.1f km" % ((game.corridor.position.z-game.car.position.z)/1000.0)
	return ""
