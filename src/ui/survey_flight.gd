extends RefCounted

# Only the title-screen camera can use this. The atlas never grants a
# beacon or calls gameplay travel, and the simulation remains paused.
const REGIONS := {
	"iron":"Central Iron Belt","metro":"Glowing Metroplex","chalk":"Chalk Basin",
	"blacktop":"Balcones Blacktop","hollow":"Crimson Hollow","scorch":"Brazos Scorch"}
var host
var world
var atlas
var camera
var active := false
var dragging := false
var last := Vector3.INF
var altitude := 0.
var destination := ""


func setup(tour) -> void:
	host = tour
	camera = tour.camera
	world = tour.shell.game.corridor
	atlas = world.atlas


func map_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and (
			event.button_index==MOUSE_BUTTON_RIGHT or
			(event.button_index==MOUSE_BUTTON_LEFT and event.double_click)):
		var click: Vector2 = event.position
		var spot: Vector2 = atlas.survey_at(click)
		if not atlas.in_map(click) or not atlas.VIEW.has_point(spot):
			return
		var name: String = atlas.nearest_beacon(click)
		var target: Vector3 = world.position+Vector3(spot.x,0.,spot.y)
		destination = "Free flight"
		if name!="":
			target = world.sectors.location(name,[0.,0.,0.])
			destination = world.sectors.catalog[name].title.split(" · ")[0]
		target.y = floor_at(target)
		atlas.observe(null)
		enter()
		# Approach from inside the map, even at San Antonio and Dallas.
		var offset := Vector3(-92. if target.x>1100. else 92.,116.,-126. if target.z>7450. else 126.)
		camera.position = target+offset
		camera.position.y = maxf(camera.position.y,floor_at(camera.position)+56.)
		camera.look_at(target)
		camera.fov = 57.
		last = camera.position
		host.cover()
	else:
		atlas.handle(event)
		if not atlas.visible:
			host.buttons.visible = not active and not host.overlay_hidden
			host.queue_redraw()


func enter() -> void:
	active = true
	host.held = false
	host.scrubbing = false
	host.buttons.hide()
	last = Vector3.INF
	camera.rotation.z = 0.


func handle(event: InputEvent) -> bool:
	if atlas.visible:
		map_input(event)
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_N:
				dragging = false
				host.held = false
				host.scrubbing = false
				host.buttons.hide()
				atlas.observe(camera)
				host.queue_redraw()
				return true
			KEY_F:
				if active:
					host.load_view(host.index,host.t)
				else:
					enter()
				return true
			KEY_R:
				if not active:
					return false
				camera.rotation = Vector3(-.31,0.,0.)
				camera.fov = 57.
				return true
			KEY_LEFT,KEY_RIGHT,KEY_SPACE:
				if not active:
					return false
				var step := int(event.physical_keycode==KEY_RIGHT)-int(event.physical_keycode==KEY_LEFT)
				host.load_view(host.index+step,host.t if step==0 else 0.)
				return true
		if active and event.physical_keycode>=KEY_1 and event.physical_keycode<=KEY_8:
			host.load_view(event.physical_keycode-KEY_1)
			return true
	if not active:
		return false
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			dragging = event.pressed
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			camera.fov = clampf(camera.fov+(-4. if event.button_index==MOUSE_BUTTON_WHEEL_UP else 4.),24.,85.)
		return true
	if event is InputEventMouseMotion:
		if dragging:
			var rot: Vector3 = camera.rotation
			rot.y -= event.relative.x*.003/host.unit
			rot.x = clampf(rot.x-event.relative.y*.003/host.unit,-1.54,1.44)
			camera.rotation = rot
		return true
	return false


func floor_at(p: Vector3) -> float:
	return world.relief.grade(p.x-world.position.x,p.z-world.position.z)


func axis(positive: Key,negative: Key) -> float:
	return float(Input.is_physical_key_pressed(positive))-float(Input.is_physical_key_pressed(negative))


func tick(delta: float) -> void:
	var p: Vector3 = camera.position
	var v := Vector3(axis(KEY_D,KEY_A),axis(KEY_E,KEY_Q),axis(KEY_S,KEY_W))
	var speed := 105. if Input.is_physical_key_pressed(KEY_SHIFT) else 22.
	p += v.limit_length().rotated(Vector3.UP,camera.rotation.y)*speed*minf(delta,.08)
	p.x = clampf(p.x,-3458.,1538.)
	p.z = clampf(p.z,-6828.,7757.)
	var floor_y := floor_at(p)
	p.y = clampf(p.y,floor_y+1.95,670.)
	altitude = p.y-floor_y
	camera.position = p
	if not last.is_finite() or last.distance_squared_to(p)>324.:
		last = p
		world.game.player.position = p
		world.refresh(p,true)
		world.director.update(p,.36,true)
	if camera.busy():
		camera.pump()


func draw(bottom: Vector2) -> void:
	var position: Vector3 = camera.position
	var region: String = REGIONS[world.director.region(position)]
	host.text_at(Vector2(38,43),"Drag to look    Scroll to zoom    R reset    H hide    Esc exit",16,host.CREAM)
	host.text_at(Vector2(39,-84),"FREE FLIGHT    /    %.0f m above ground"%altitude,16,host.GOLD,bottom)
	host.text_at(Vector2(38,-36),region,32,host.CREAM,bottom)
	host.text_at(Vector2(545,-77),"WASD move     Q / E down / up     Shift fast",18,host.CREAM,bottom)
	host.text_at(Vector2(545,-39),"N map         F return to tour",18,host.GOLD,bottom)
