extends Control

# Launched from the title screen, before a save is loaded. The simulation
# stays paused. Leaving discards the survey scene and restores the title.
const Survey = preload("res://ui/survey_flight.gd")
const Flight = preload("res://world/flight_path.gd")
const MAP = preload("res://world/corridor_relief.png")
const INK := Color("111715")
const GOLD := Color("ffbd57")
const CREAM := Color("fff0cf")
const MUTED := Color("c2c5af")
enum Phase { COVER, PREPARE, STREAM, SETTLE, SHOW, PLAY, FINISH, EXIT }
var shell
var camera := Flight.new()
var flight := Survey.new()
var phase := Phase.COVER
var keys := Flight.SHOTS.keys()
var itinerary := 0
var switcher: Button
var index := 0
var start_view := -1
var start_motion := false
var start_model := -1
var t := 0.
var stopped := false
var overlay_hidden := false
var held := false
var scrubbing := false
var pan := Vector2.ZERO
var zoom := 0.
var buttons := HBoxContainer.new()
var toggle: Button
var curtain := 1.
var warm := 0
var unit := 1.


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	shell = get_parent()
	theme = shell.root.theme
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shell.game.get_parent().add_child(camera)
	shell.game.player.hide()
	flight.setup(self)
	add_child(buttons)
	button("←",jump.bind(-1),"Previous view  [Left]")
	toggle = button("Pause",pause_tour,"Pause or resume  [Space]")
	button("→",jump.bind(1),"Next view  [Right]")
	switcher = button("Cities   C",cycle,"Change tour  [C]  ·  Terrain, cities, Rangers")
	button("Exit",leave,"Back to title  [Esc]")
	resized.connect(arrange)
	arrange()
	load_view(0)
	if start_model>=0:
		flight.lens.visit(flight,start_model)
	elif start_motion:
		flight.play_from_here()
	elif start_view>=0:
		flight.selected = start_view-1
		flight.visit(1)


func button(caption: String,action: Callable,hint: String) -> Button:
	var item := Button.new()
	item.text = caption
	item.tooltip_text = hint
	item.focus_mode = Control.FOCUS_NONE
	item.pressed.connect(action)
	buttons.add_child(item)
	return item


func arrange() -> void:
	unit = clampf(minf(size.x/1280.,size.y/720.),.59,2.4)
	var width := 0.
	for item: Button in buttons.get_children():
		var w := 114. if item==toggle else (89. if item.text=="Exit" else 59.)
		w = (137. if item==switcher else w)*unit
		item.add_theme_font_size_override("font_size",roundi(18*unit))
		item.custom_minimum_size = Vector2(w,46*unit)
		width += w
	buttons.add_theme_constant_override("separation",roundi(8*unit))
	buttons.size = Vector2(width+32*unit,48*unit)
	buttons.position = size-Vector2(buttons.size.x+39*unit,86*unit)
	queue_redraw()


func load_view(i: int,at := 0.) -> void:
	index = posmod(i,keys.size())
	camera.select(shell.game.corridor,keys[index])
	flight.active = false
	flight.dragging = false
	t = at
	scrubbing = false
	held = false
	pan = Vector2.ZERO
	zoom = 0.
	cover()


func cover() -> void:
	phase = Phase.COVER
	curtain = 1.
	buttons.hide()
	queue_redraw()


func cycle(direction := 1) -> void:
	if phase not in [Phase.PLAY,Phase.FINISH] or flight.active or flight.atlas.visible:
		return
	itinerary = posmod(itinerary+direction,Flight.ITINERARIES.size())
	keys = Flight.ITINERARIES[itinerary].keys()
	switcher.text = Flight.TITLES[(itinerary+1)%Flight.TITLES.size()]+"   C"
	stopped = false
	load_view(0)


func jump(step: int) -> void:
	if phase not in [Phase.PLAY,Phase.FINISH]:
		return
	if phase==Phase.FINISH:
		stopped = false
	load_view(index+step)


func seek(i: int,at: float) -> void:
	if phase not in [Phase.PLAY,Phase.FINISH]:
		return
	if index!=i:
		load_view(i,at)
		return
	phase = Phase.PLAY
	t = at
	toggle.text = "Resume" if stopped else "Pause"
	camera.frame(t,pan,zoom)
	queue_redraw()


func pause_tour() -> void:
	if phase==Phase.FINISH:
		jump(1)
	elif phase==Phase.PLAY:
		stopped = not stopped
		toggle.text = "Resume" if stopped else "Pause"
		queue_redraw()


func leave() -> void:
	if phase==Phase.EXIT:
		return
	phase = Phase.EXIT
	get_viewport().disable_3d = false
	shell.to_title.call_deferred()


func _input(event: InputEvent) -> void:
	if phase in [Phase.PLAY,Phase.FINISH] and flight.handle(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE: leave()
			KEY_LEFT: jump(-1)
			KEY_RIGHT: jump(1)
			KEY_SPACE: pause_tour()
			KEY_C: cycle(-1 if event.shift_pressed else 1)
			KEY_H:
				overlay_hidden = not overlay_hidden
				buttons.visible = not flight.active and not overlay_hidden and phase in [Phase.PLAY,Phase.FINISH]
			KEY_R:
				pan = Vector2.ZERO
				zoom = 0.
			_:
				var slot: int = event.physical_keycode-KEY_1
				if slot<0 or slot>=keys.size():
					return
				seek(slot,0.)
		get_viewport().set_input_as_handled()
		queue_redraw()


func chapter_at(x: float) -> float:
	var fraction := (x-39.*unit)/maxf(1.,size.x-78.*unit)
	return clampf(fraction,0.,.99999)*keys.size()


func _gui_input(event: InputEvent) -> void:
	if phase not in [Phase.PLAY,Phase.FINISH] or flight.active or flight.atlas.visible:
		return
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			if not event.pressed:
				held = false
				scrubbing = false
			elif not overlay_hidden and event.position.y>size.y-32.*unit:
				var chapter := chapter_at(event.position.x)
				scrubbing = floori(chapter)==index
				seek(floori(chapter),fposmod(chapter,1.))
			else:
				held = true
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			zoom = clampf(zoom+(-4. if event.button_index==MOUSE_BUTTON_WHEEL_UP else 4.),-30.,31.)
	if scrubbing and event is InputEventMouseMotion:
		seek(index,clampf(chapter_at(event.position.x)-index,0.,1.))
	elif held and event is InputEventMouseMotion:
		pan -= event.relative*(.003/unit)
		pan.y = clampf(pan.y,-1.,1.)


func _process(dt: float) -> void:
	if flight.atlas.visible:
		return
	match phase:
		Phase.COVER:
			# Let the locator map paint before the first streaming request.
			phase = Phase.PREPARE
		Phase.PREPARE:
			if flight.active:
				camera.stage(camera.position)
			else:
				camera.frame(t)
				camera.stage()
			phase = Phase.STREAM
		Phase.STREAM:
			for step in 12:
				if not camera.busy():
					phase = Phase.SETTLE
					break
				camera.pump()
		Phase.SETTLE:
			if flight.active and flight.lens.selected>=0:
				flight.lens.frame(flight)
			camera.reveal()
			warm = 3
			phase = Phase.SHOW
		Phase.SHOW:
			if warm>0:
				warm -= 1
				return
			curtain = maxf(0.,curtain-minf(dt,.08)*3.)
			if curtain==0.:
				phase = Phase.PLAY
				buttons.visible = not flight.active and not overlay_hidden
				toggle.text = "Resume" if stopped else "Pause"
		Phase.PLAY,Phase.FINISH:
			if flight.active or (not stopped and not scrubbing):
				camera.scenery(minf(dt,.1))
			if flight.active:
				flight.tick(dt)
				queue_redraw()
				return
			if not stopped and not scrubbing:
				t = minf(1.,t+minf(dt,.1)*Flight.FPS/float(camera.shot[1]))
			camera.frame(t,pan,zoom)
			if t==1. and not stopped and not scrubbing:
				if index==keys.size()-1:
					phase = Phase.FINISH
					stopped = true
					overlay_hidden = false
					buttons.show()
					toggle.text = "Replay"
				else:
					load_view(index+1)
	queue_redraw()


func text_at(at: Vector2,words: String,px: float,color: Color,offset := Vector2.ZERO) -> void:
	var font := get_theme_default_font()
	var pos := at*unit+offset
	var h := roundi(px*unit)
	draw_string_outline(font,pos,words,HORIZONTAL_ALIGNMENT_LEFT,-1,h,4,INK)
	draw_string(font,pos,words,HORIZONTAL_ALIGNMENT_LEFT,-1,h,color)


func locator() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	var width := minf(size.x*.89,size.y*2.)
	var span := Vector2(width*5000./14589.,width)
	var mid := size*.5-Vector2.UP*23.*unit
	draw_set_transform(mid,PI*.5)
	draw_texture_rect(MAP,Rect2(-span*.5,span),false,Color(.72,.67,.56))
	var atlas = shell.game.corridor.atlas
	var ratio := width/14589.
	var corner: Vector2 = mid-(atlas.VIEW.get_center()*ratio).rotated(PI*.5)
	draw_set_transform(corner,PI*.5,Vector2.ONE*ratio)
	for i in range(atlas.routes.size()-1,-1,-1):
		if i in [3,4]:
			continue
		draw_polyline(atlas.routes[i],INK,(3.3 if i==0 else 2.)*unit/ratio,true)
		draw_polyline(atlas.routes[i],GOLD if i==0 else MUTED,(1.75 if i==0 else .85)*unit/ratio,true)
	draw_set_transform(Vector2.ZERO)
	if flight.active:
		var p := Vector2(camera.position.x,camera.position.z)
		var uv := (p+Vector2(3460,6830))/Vector2(5000,14589)
		var eye := mid+((uv-Vector2.ONE*.5)*span).rotated(PI*.5)
		draw_circle(eye,6.*unit,GOLD)
		draw_arc(eye,16.*unit,0,TAU,48,GOLD,3.*unit,true)
		text_at(Vector2(57,77),"TEXAS    /    "+flight.mode_name(),20,GOLD)
		text_at(Vector2(55,128),flight.destination,39,CREAM)
		text_at(Vector2(57,-45),"Loading terrain",18,MUTED,Vector2.DOWN*size.y)
		text_at(Vector2(-185,-45),"Esc   Exit",18,CREAM,size)
		return
	for i in keys.size():
		var p: Array = Flight.ITINERARIES[itinerary][keys[i]][3]
		var uv := (Vector2(p[0],p[2])+Vector2(3460,6830))/Vector2(5000,14589)
		var at := mid+((uv-Vector2.ONE*.5)*span).rotated(PI*.5)
		draw_circle(at,8.*unit,INK)
		draw_circle(at,5.*unit,GOLD if i==index else MUTED)
		if i==index:
			draw_arc(at,17*unit,0,TAU,48,GOLD,3.*unit,true)
	text_at(Vector2(57,77),"%s    /    %02d OF %02d"%[Flight.TITLES[itinerary].to_upper(),index+1,keys.size()],20,GOLD)
	text_at(Vector2(55,128),camera.shot[0],39,CREAM)
	text_at(Vector2(57,-45),"Loading terrain    /    "+camera.region,18,MUTED,Vector2.DOWN*size.y)
	text_at(Vector2(-185,-45),"Esc   Exit",18,CREAM,size)


func _draw() -> void:
	if not camera.shot or phase==Phase.EXIT or flight.atlas.visible:
		return
	if curtain>0.:
		modulate.a = curtain
		locator()
		return
	modulate.a = 1.
	if overlay_hidden:
		return
	var bottom := Vector2(0,size.y)
	draw_rect(Rect2(bottom+Vector2.UP*122.*unit,Vector2(size.x,122.*unit)),Color("0d1513dc"))
	if flight.active:
		flight.draw(bottom)
		return
	text_at(Vector2(39,-84),"%02d    /    %s"%[index+1,camera.region.to_upper()],16,GOLD,bottom)
	text_at(Vector2(38,-42),camera.shot[0],33,CREAM,bottom)
	var step := (size.x-78.*unit)/keys.size()
	for i in keys.size():
		var start := Vector2(39*unit+i*step,size.y-16.*unit)
		var width := Vector2.RIGHT*(step-6.*unit)
		draw_line(start,start+width,Color("776348"),3.*unit)
		if i<=index:
			draw_line(start,start+width*(t if i==index else 1.),GOLD,3.*unit)
	var hint := "Drag to look    Scroll to zoom    1–8 scenes    C tour    F free flight    N map    R reset    H hide"
	if Survey.has_sights():
		hint += "    G models    V play    B list"
	text_at(Vector2(38,43),hint,16,CREAM)
