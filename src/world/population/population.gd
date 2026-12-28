extends Node3D

# Outdoor life uses the same depot-relative positions as the atlas and
# player. No NPCs or trade timers are simulated in unloaded neighbourhoods.
const Site = preload("res://world/population/site.gd")
const RangeBook = preload("res://world/rangers/range.gd")
const Holdings = preload("res://world/population/holdings.gd")
var world
var traffic := preload("res://world/population/shipments.gd").new()
var book := {}
var active := {}
var last := Vector3.INF


func setup(corridor) -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	world = corridor
	traffic.setup(self)
	preload("res://world/population/streets.gd").register(self)
	preload("res://world/population/corners.gd").register(self)
	preload("res://world/population/posts.gd").register(self)
	for key: String in RangeBook.OFFICES:
		var row: Array = RangeBook.OFFICES[key]
		register(key,Vector2(row[2],row[3]),row[4],Holdings.staff)
	for key: String in RangeBook.sites:
		var site: Dictionary = RangeBook.sites[key]
		register(key,site.center,site.angle,Holdings.staff)


func register(key: String,point: Vector2,yaw: float,staff: Callable,radius := 237.) -> void:
	book[key] = {"point":point,"yaw":yaw,"staff":staff,"radius":radius}


func enter(key: String,row: Dictionary) -> void:
	var p := Vector3(row.point.x,0.,row.point.y)
	p.y = world.relief.grade(p.x-world.position.x,p.z-world.position.z)
	var site := Site.new()
	site.begin(world,self,key,p,row.yaw)
	row.staff.call(site,key)
	site.finish()
	active[key] = site


func close() -> void:
	traffic.close()
	for site: Site in active.values():
		site.body.queue_free()
	active.clear()
	last = Vector3.INF


func stream(at: Vector3,observer: bool) -> void:
	if not observer and last.distance_squared_to(at)<12.*12.:
		return
	last = at
	var visitor := Vector2(at.x,at.z)
	for key: String in book:
		var row: Dictionary = book[key]
		var radius: float = row.radius
		var d := visitor.distance_squared_to(row.point)
		if active.has(key):
			if d>(radius+58.)*(radius+58.):
				active[key].body.queue_free()
				active.erase(key)
		elif d<radius*radius:
			enter(key,row)


func advance(dt: float,at: Vector3,observer := false) -> void:
	traffic.advance(dt,at,observer)
	var visitor := Vector3.INF if observer or world.game.car.driving else at
	for site: Site in active.values():
		if at.distance_squared_to(site.datum)<211.*211.:
			site.advance(dt,visitor)
