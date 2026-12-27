extends RefCounted

# Only the title-screen camera can use this. The atlas never grants a
# beacon or calls gameplay travel, and the simulation remains paused.
const REGIONS := {
	"iron":"Central Iron Belt","metro":"Glowing Metroplex","chalk":"Chalk Basin",
	"blacktop":"Balcones Blacktop","hollow":"Crimson Hollow","scorch":"Brazos Scorch"}
const Stock = preload("res://world/model_stock.gd")
# A marker specifies a real subject in world or site coordinates. The offset
# is relative to the subject's foot and the camera aims at the given height.
const SIGHTS := [
	["Brazos Boneyard  /  Ditch Dog","",80, -8.71,-12.35,.41,Vector3(.91,1.03,2.56),36.],
	["Brazos Boneyard  /  Randy","",33, -8.,-17.,.91,Vector3(.98,2.03,2.66),43.],
	["Sunset Service  /  Fuel island","",50, -307.,1598.4,1.25,Vector3(-3.47,2.5,7.1),55.],
	["Sunset Service  /  Motor yard","",46, -300.,1596.,2.8,Vector3(-15.8,5.8,14.7),54.],
	["Sunset Service  /  Windmill","",57, -289.3,1616.3,7.2,Vector3(-9.,4.4,16.9),54.],
	["Fort Hood  /  Recon armory","fort_hood",24, 66.,17.,1.29,Vector3(-1.25,1.52,5.36),44.],
	["Fort Hood  /  Equipment rack","fort_hood",4, 28.7,16.5,1.27,Vector3(-.68,1.58,4.56),42.],
	["Wattz  /  Robot detail","wattz",37, 104.,1.,1.03,Vector3(.23,1.51,4.63),56.],
	["San Antone  /  Mission clinic","mission",52, 49.,-22.,1.,Vector3(3.7,2.42,6.47),49.],
	["Nuk-ee’s  /  Motorcycles","nukees",47, 31.5,-31.,.85,Vector3(-1.24,1.61,6.46),46.],
	["Paluxy Canyon  /  Crash site","paluxy",43, -11.,10.,1.71,Vector3(-2.93,2.63,14.17),50.],
	["Round Rock  /  Store window","mart",51, 39.5,-5.1,1.15,Vector3(1.53,2.24,5.46),54.]]
var selected := -1
var lens := preload("res://ui/field_lens.gd").new()
var host
var world
var atlas
var camera
var active := false
var dragging := false
var last := Vector3.INF
var altitude := 0.
var destination := ""
var station := Vector3.INF
var subject := Vector3.INF
var rolling := false
var travel := 0.
const PASS_FRAMES := 60
# Signed arc, dolly scale and vertical rise. Motor yard and windmill get
# wider sweeps. Indoor display cases stay inside the entrance posts.
const ARCS := [
	Vector3(.21,.12,.09), Vector3(-.27,.11,.28), Vector3(.16,.19,-.54),
	Vector3(-.33,.12,2.19),Vector3(-.28,.1,2.9), Vector3(.29,.14,.34),
	Vector3(-.19,.17,-.27),Vector3(.18,.095,-.26),Vector3(.27,.16,.41),
	Vector3(-.31,.13,.29),Vector3(.33,.18,1.36),Vector3(.18,.14,-.32)]


static func has_sights() -> bool:
	for view: Array in SIGHTS:
		if Stock.available(view[2]):
			return true
	return false


func mode_name() -> String:
	if active and lens.selected>=0:
		return lens.place(lens.selected).to_upper()
	if rolling and active:
		return "MODEL TOUR    /    %02d OF %02d"%[selected+1,SIGHTS.size()]
	if selected>=0 and destination==SIGHTS[selected][0]:
		return "CLOSE-UP    /    %02d OF %02d"%[selected+1,SIGHTS.size()]
	return "FREE FLIGHT"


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
		if atlas.factions.RangeBook.OFFICES.has(name):
			var pin: Vector2 = atlas.factions.anchor(name)
			target = Vector3(pin.x,0.,pin.y)
			destination = atlas.factions.RangeBook.OFFICES[name][0]
		elif name!="":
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
	lens.selected = -1
	rolling = false
	station = Vector3.INF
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
			KEY_V:
				if not has_sights():
					return false
				if rolling:
					rolling = false
				else:
					play_from_here()
				return true
			KEY_B:
				if not Stock.ready():
					return false
				dragging = false
				host.held = false
				host.scrubbing = false
				host.shell.open("model_index")
				return true
			KEY_G:
				if active and lens.selected>=0:
					lens.move(self,-1 if event.shift_pressed else 1)
					return true
				if not has_sights():
					return false
				visit(-1 if event.shift_pressed else 1)
				return true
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
					destination = "Free flight"
					enter()
				return true
			KEY_R:
				if not active:
					return false
				rolling = false
				if lens.selected>=0:
					lens.visit(self,lens.selected)
					return true
				if station.is_finite():
					compose(selected)
					last = Vector3.INF
					return true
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
			rolling = false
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


func visit(direction: int) -> void:
	if selected<0 and direction<0:
		selected = 0
	for i: int in SIGHTS.size():
		selected = posmod(selected+direction,SIGHTS.size())
		var row: Array = SIGHTS[selected]
		if not Stock.available(row[2]):
			continue
		enter()
		dragging = false
		compose(selected)
		last = camera.position
		host.cover()
		return


func compose(index: int) -> Vector3:
	var row: Array = SIGHTS[index]
	var target := Vector3(row[3],0.,row[4])
	if row[1]!="":
		target = world.sectors.location(row[1],[row[3],0.,row[4]])
		if row[1]=="mart":
			# Same permanent floor as the checkouts and room furnishings.
			target.y = world.sectors.location("mart",[20.,3.2,-17.]).y
	elif index>=2:
		target.y = floor_at(target)
	destination = row[0]
	camera.position = target+row[6]
	camera.position.y = maxf(camera.position.y,floor_at(camera.position)+.85)
	target.y += float(row[5])
	camera.look_at(target)
	camera.fov = row[7]
	station = camera.position
	subject = target
	return target


func track(t: float) -> void:
	var arc: Vector3 = ARCS[selected]
	var u := t-.5
	var arm := (station-subject).rotated(Vector3.UP,u*arc.x)
	var eye := subject+arm*(1.-u*arc.y)+Vector3.UP*u*arc.z
	eye.y = maxf(eye.y,floor_at(eye)+.85)
	camera.position = eye
	camera.look_at(subject)


func play_from_here() -> void:
	if not active or not station.is_finite() or lens.selected>=0:
		selected = -1
		visit(1)
	rolling = true
	travel = 0.
	track(0.)


func advance(delta: float) -> void:
	travel = minf(1.,travel+minf(delta,.1)/5.)
	track(travel)
	altitude = camera.position.y-floor_at(camera.position)
	if travel==1.:
		for i: int in range(selected+1,SIGHTS.size()):
			if Stock.available(SIGHTS[i][2]):
				visit(1)
				play_from_here()
				return
		rolling = false


func floor_at(p: Vector3) -> float:
	return world.relief.grade(p.x-world.position.x,p.z-world.position.z)


func axis(positive: Key,negative: Key) -> float:
	return float(Input.is_physical_key_pressed(positive))-float(Input.is_physical_key_pressed(negative))


func tick(delta: float) -> void:
	var p: Vector3 = camera.position
	var v := Vector3(axis(KEY_D,KEY_A),axis(KEY_E,KEY_Q),axis(KEY_S,KEY_W))
	if rolling and v.is_zero_approx():
		advance(delta)
		return
	rolling = false
	var speed := 105. if Input.is_physical_key_pressed(KEY_SHIFT) else 22.
	p += v.limit_length().rotated(Vector3.UP,camera.rotation.y)*speed*minf(delta,.08)
	p.x = clampf(p.x,-3458.,1538.)
	p.z = clampf(p.z,-6828.,7757.)
	var floor_y := floor_at(p)
	var clearance := .47 if lens.selected>=0 else .85
	p.y = clampf(p.y,floor_y+(clearance if station.is_finite() else 1.95),670.)
	if station.is_finite() and p.distance_squared_to(station)>3600.:
		station = Vector3.INF
		destination = "Free flight"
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
	var hint := "Drag to look    Scroll to zoom    R reset    H hide    Esc exit"
	if lens.selected>=0:
		hint += "    G next    Shift G previous    B list"
	elif has_sights():
		hint += "    G next    Shift G previous    B list"
		hint += "    V hold" if rolling else "    V play"
	host.text_at(Vector2(38,43),hint,16,host.CREAM)
	host.text_at(Vector2(39,-84),mode_name()+"    /    %.0f m above ground"%altitude,16,host.GOLD,bottom)
	var caption := region
	if station.is_finite():
		caption = destination
	host.text_at(Vector2(38,-36),caption,25,host.CREAM,bottom)
	host.text_at(Vector2(545,-77),"WASD move     Q / E down / up     Shift fast",18,host.CREAM,bottom)
	host.text_at(Vector2(545,-39),"N map         F return to tour",18,host.GOLD,bottom)
