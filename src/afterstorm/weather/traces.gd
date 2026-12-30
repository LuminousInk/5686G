extends RefCounted

# A moving working set of the last 96 occupied squares. A crossing boot can
# update four tiles. Unvisited ground costs one byte per 1.5 m square. The
# material reads density and deposition time, so no decal floats on a step.
const COUNT := 96
const RANGE := 80
const SIZE := 128
const PITCH := 1.5
const OFFSET := Vector2(40,40)
const GRACE := 98.
const Tread = preload("tread.gd")
const WAVES := 6
var host
var car
var game
var palette := Tread.new()
var deck := {}
var layers: Array[Image] = []
var atlas := Texture2DArray.new()
var index := Image.create_empty(RANGE,RANGE,false,Image.FORMAT_R8)
var map := ImageTexture.new()
var receivers: Array[ShaderMaterial] = []
var updates := {}
var map_dirty := false
var washed := 0.
var clock := 0.
var available := PackedInt32Array()
var soles := Vector2.ZERO
var last := PackedVector3Array()
var rings := PackedVector4Array()
var cursor := 0
var wash_later := 0.
var pressed := 0
var splashed := 0
var jobs := 0


func setup(station) -> void:
	host = station
	game = host.game
	car = game.car
	game.story.fired.connect(clear)
	host.sound.footfall.connect(plant)
	game.armory.contacted.connect(contact)
	var empty := Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGH)
	layers.resize(COUNT)
	layers.fill(empty)
	var result := atlas.create_from_images(layers)
	if result!=OK:
		push_error("Unable to reserve the floor print atlas")
		return
	map.set_image(index)
	var floor_shader := preload("../landscape/apron.gdshader")
	for row in host.skyline.coatings.receivers:
		var paint: ShaderMaterial = row[2]
		if paint.shader==floor_shader:
			receivers.append(paint)
			paint.set_shader_parameter("prints",atlas)
			paint.set_shader_parameter("print_map",map)
	last.resize(4)
	rings.resize(WAVES)
	clear("restored")


func clear(id: String) -> void:
	if id!="restored":
		return
	index.fill(Color.BLACK)
	map_dirty = true
	available.clear()
	for i in COUNT:
		available.append(COUNT-i-1)
	deck.clear()
	updates.clear()
	soles = Vector2.ZERO
	last.fill(Vector3.INF)
	rings.fill(Vector4.ZERO)
	wash_later = 0.
	washed = 0.
	clock = 0.
	for paint in receivers:
		paint.set_shader_parameter("disturbances",rings)
		paint.set_shader_parameter("tread_time",Vector2(-1.,0.))


func recycle(tile: Vector2i) -> void:
	var layer: int = deck[tile].layer
	index.set_pixelv(tile,Color.BLACK)
	available.append(layer)
	updates.erase(layer)
	deck.erase(tile)
	map_dirty = true


func page(tile: Vector2i) -> int:
	if not deck.has(tile):
		if available.is_empty():
			var oldest: Vector2i = deck.keys()[0]
			for other in deck:
				if deck[other].last<deck[oldest].last:
					oldest = other
			recycle(oldest)
		var id := available[available.size()-1]
		available.resize(available.size()-1)
		deck[tile] = {"layer":id,"last":washed}
		layers[id] = Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGH)
		index.set_pixelv(tile,Color((1.+id)/255.,0,0))
		map_dirty = true
	var number: int = deck[tile].layer
	deck[tile].last = washed
	updates[number] = true
	return number


func press(at: Vector2, axis: Vector2, amount: float, side: int) -> void:
	if maxf(absf(at.x),absf(at.y))>59.4:
		return
	var pixel := Vector2i(((at/PITCH+OFFSET)*SIZE).round())-Tread.HALF
	var shape := palette.turn(axis,side)
	var ink := clampf(amount,.03,.96)
	palette.ink.fill(Color(ink,ink*washed,0))
	var a := pixel/SIZE
	var b := (pixel+Vector2i.ONE*(Tread.SIZE-1))/SIZE
	var rect := Rect2i(0,0,Tread.SIZE,Tread.SIZE)
	for k in range(a.y,b.y+1):
		for j in range(a.x,b.x+1):
			var tile := Vector2i(j,k)
			var layer := page(tile)
			layers[layer].blit_rect_mask(palette.ink,shape,rect,pixel-tile*SIZE)
	pressed += 1


func wave(at: Vector3, force: float) -> void:
	rings[cursor] = Vector4(at.x,at.z,0.,force)
	cursor = (cursor+1)%WAVES
	splashed += 1
	wash_later = 1.42


func plant(stood: Vector3, strength: float, side: int, pool: bool, surface: StringName) -> void:
	var wet: float = 1. if pool else host.moisture_at(stood)
	var sole := 0 if side<0 else 1
	soles[sole] = maxf(wet,soles[sole]*.64)
	if surface not in [&"DepotYard",&"TurntableOil"]:
		return
	var toe: Vector3 = -game.player.global_basis.z
	var path := Vector2(toe.x,toe.z).rotated(side*.092)
	var load := (.16+.68*soles[sole])*clampf(.46+strength*.51,.5,1.25)
	press(Vector2(stood.x,stood.z),path,load,side)
	if wet>.17:
		wave(stood,strength*wet)


func contact(body: Object, point: Vector3, normal: Vector3, _material: String) -> void:
	if not body is Node or body.name not in [&"DepotYard",&"TurntableOil"] or normal.y<.54:
		return
	var wet: float = 1. if point.y<-.11 else host.moisture_at(point)
	if wet>.17:
		wave(point,2.*wet)
		game.score.bank.at("step.splash",point,-5.,1.34)


func wheels() -> void:
	var speed: float = car.linear_velocity.length()
	if not car.driving or speed<.19 or car.position.length_squared()>61.*61.:
		last.fill(Vector3.INF)
		return
	for i in 4:
		var wheel: TruckWheel = car.wheels[i]
		if not wheel.grounded or not is_instance_valid(wheel.ground) or wheel.ground.name!=&"DepotYard":
			last[i] = Vector3.INF
			continue
		var point := wheel.point
		var wet: float = 1. if point.y<-.11 else host.moisture_at(point)
		if wet<.1:
			last[i] = Vector3.INF
			continue
		var gap := last[i].distance_to(point)
		if gap<.068:
			continue
		var num := clampi(ceili(gap/.097),1,5) if gap<1. else 1
		var mark := Vector2(wheel.forward.x,wheel.forward.z)
		for j in num:
			var p := point if j==0 else point.lerp(last[i],float(j)/num)
			press(Vector2(p.x,p.z),mark,.62*wet,0)
		if i<2 and speed>1.46 and (point.y<-.11 or wet>.49):
			wave(point,clampf(speed*.28,.3,1.8)*wet)
		last[i] = point


func tick(delta: float) -> void:
	clock += delta
	if host.wetness>.08 or car.driving:
		wheels()
	if not deck.is_empty():
		washed += delta*(.83+host.rain*6.8+host.front*4.3)
		if clock>1.:
			clock = 0.
			for key in deck.keys():
				if washed-deck[key].last>GRACE:
					recycle(key)
	# Keep half-precision times in the range that still resolves a second.
	if washed>1800.:
		clear("restored")
	for layer in updates:
		atlas.update_layer(layers[layer],layer)
		jobs += 1
	updates.clear()
	var changed := map_dirty
	if map_dirty:
		map.update(index)
		map_dirty = false
	var moving := wash_later>0.
	if moving:
		for i in WAVES:
			rings[i].z += delta
		wash_later -= delta
	if moving or changed or not deck.is_empty():
		var times := Vector2(washed if not deck.is_empty() else -1.,maxf(0.,wash_later))
		for paint in receivers:
			paint.set_shader_parameter("tread_time",times)
			if moving:
				paint.set_shader_parameter("disturbances",rings)
