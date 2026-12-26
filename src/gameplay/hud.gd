extends CanvasLayer

const INK := Color("ffda89")
var labels := {}
var bars := []


func _ready() -> void:
	for id in ["hp","ap","ammo","weapon_name","weapon_controls","caps","bearing","prompt","cross","notice","panel","waves","supplies"]:
		var label := Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_color",INK)
		label.add_theme_color_override("font_outline_color",Color("241810"))
		label.add_theme_constant_override("outline_size",5)
		label.add_theme_font_size_override("font_size",18)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if id in ["prompt","notice","weapon_name"]:
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if id == "panel":
			var style := StyleBoxFlat.new()
			style.bg_color = Color("141713ed")
			style.set_content_margin_all(16)
			label.add_theme_stylebox_override("normal",style)
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(label)
		labels[id] = label
	for i in 2:
		var bar := ProgressBar.new()
		bar.show_percentage = false
		for key in ["background","fill"]:
			var style := StyleBoxFlat.new()
			style.bg_color = INK if key == "fill" else Color("261d14")
			bar.add_theme_stylebox_override(key,style)
		add_child(bar)
		bars.append(bar)


func place(label: Label, text: String, x: float, y: float, width := 0.0) -> void:
	label.visible = not text.is_empty()
	label.text = text
	label.size = Vector2(width,0)
	label.position = Vector2(x,y)-label.size*.5


func update_info(game) -> void:
	var size := get_viewport().get_visible_rect().size
	var mid := size.x/2
	var w := minf(200,mid-32)
	var compact := size.x <= 760.0
	var text_width := minf(620.0,size.x-32.0)
	var reserve: int = game.bag.count(game.weapon.ammo_id)
	for i in 2:
		var x := 20+w/2 if i == 0 else size.x-20-w/2
		var value: int = game.hp if i == 0 else game.ap
		bars[i].size = Vector2(w,7)
		bars[i].position = Vector2(x-w/2,size.y-57)
		bars[i].max_value = game.progress.max_hp() if i==0 else 100
		bars[i].value = value
		place(labels.hp if i == 0 else labels.ap,("HP   " if i == 0 else "AP   ")+str(value),x,size.y-77)
	var ammo_text := "%02d | %03d" % [game.rounds,reserve] if compact else "%s   %02d  |  %03d" % [game.weapon.name,game.rounds,reserve]
	place(labels.ammo,ammo_text,size.x-20-w/2,size.y-29)
	place(labels.weapon_name,str(game.weapon.name) if compact else "",size.x-20-w/2,size.y-125,w)
	place(labels.caps,"%d CAPS" % game.bag.count("caps"),20+w/2,size.y-29)
	var controls: String = "1–5  Switch   ·   R  Reload" if game.armory.can_aim() and size.y>=520 else ""
	place(labels.weapon_controls,controls,mid,size.y-161 if compact else size.y-77)
	var supplies_text := "Tab · Field Pad" if compact else "TAB   Field Pad     •     Food %d     Water %d     Junk %d" % [game.bag.count("food"),game.bag.count("water"),game.pad.junk.size()]
	labels.supplies.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if compact else TextServer.AUTOWRAP_OFF
	place(labels.supplies,supplies_text,20+w/2 if compact else mid,size.y-125 if compact else size.y-29,w if compact else 0.0)
	var cardinal: String = ["N","W","S","E"][posmod(roundi(game.player.rotation.y/(PI/2)),4)]
	place(labels.bearing,"·   —   "+cardinal+"   —   ·",mid,28)
	var assault = game.yard.defense
	var status := ""
	if assault.active:
		var count: Array = assault.counts()
		status = "WEST  %d     SOUTH  %d     EAST  %d" % [count[1],count[2],count[0]]
	place(labels.waves,status,mid,58)
	place(labels.cross,"×" if game.hit else "+",mid,size.y*.5)
	var action: String = game.focus()
	place(labels.prompt,"E   "+action if action else "",mid,size.y*.67,text_width)
	place(labels.notice,game.message if game.ttl else "",mid,size.y*.74,text_width)
	place(labels.panel,game.modal,mid,size.y*.5,minf(620,size.x-32))
	if game.yard.selected >= 0:
		labels.ammo.hide()
		labels.weapon_name.hide()
		place(labels.prompt,game.yard.hint,mid,size.y*.67,text_width)
	if game.car.driving:
		labels.weapon_name.hide()
		var speed := roundi(game.car.linear_velocity.length()*3.6)
		place(labels.ammo,"%d km/h" % speed,size.x-20-w/2,size.y-29)
		var gear: Dictionary = game.car.mounts
		place(labels.supplies,"" if compact else "LMB   %s     •     RMB   %s" % [gear.roof_mount.capitalize() if gear.roof_mount else "Empty roof",gear.hood_mount.capitalize() if gear.hood_mount else "Empty hood"],mid,size.y-29)
		labels.cross.hide()
		place(labels.prompt,game.focus(),mid,size.y*.82,text_width)
		if game.corridor.active:
			var north: float = (game.corridor.position.z-game.car.position.z)/1000.0
			place(labels.waves,"Corridor    •    %.1f km from San Antonio" % north,mid,58)
	if game.modal:
		labels.cross.hide()
		labels.prompt.hide()
