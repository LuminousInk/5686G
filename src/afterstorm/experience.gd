extends Node3D

# One live presentation follows the session through travel and restore.
var game
var sound := preload("res://afterstorm/soundscape.gd").new()
var skyline := preload("res://afterstorm/skyline.gd").new()
var shop := preload("res://afterstorm/power/shop.gd").new()
var weather := preload("res://afterstorm/weather/front.gd").new()
var grid := preload("res://afterstorm/power/service.gd").new()
var impacts := preload("ordnance/impacts.gd").new()
var copper := preload("power/electrical.gd").new()
var tracks := preload("weather/traces.gd").new()
var shower := preload("weather/precipitation.gd").new()
var hands := preload("held_light.gd").new()
var watch := preload("power/watch.gd").new()
var clock := 0.
var daylight := 1.
var cloud := .08
var rain := 0.
var front := 0.
var wetness := 0.
var wind := Vector3(1.3,0,2.5)
var flash := 0.


# A scenario fixes the size of its probe atlas at construction. The yard
# fits in 16 slots. Allocate it before loading any physics or world nodes.
static func prepare(view: Viewport) -> void:
	var key := "rendering/reflections/reflection_atlas/reflection_count"
	if ProjectSettings.get_setting(key,64)<=16:
		return
	ProjectSettings.set_setting(key,16)
	var previous := view.world_3d
	if previous:
		view.world_3d = previous.duplicate()


func _ready() -> void:
	name = "Afterstorm"
	game = get_parent()
	add_child(sound)
	sound.setup(game)
	# Run after Hours, which still owns the clock and the yard's light curve.
	process_priority = 6
	add_child(skyline)
	skyline.setup(game)
	shop.setup(game)
	add_child(grid)
	grid.setup(game)
	add_child(weather)
	weather.setup(self)
	add_child(shower)
	shower.setup(self)
	tracks.setup(self)
	add_child(copper)
	copper.setup(self)
	add_child(impacts)
	impacts.setup(self)
	add_child(watch)
	watch.setup(self)


func _physics_process(delta: float) -> void:
	clock += delta
	daylight = clampf(1.-game.director.hours.yard.amount,0.,1.)
	weather.tick(delta)
	impacts.tick(delta)
	copper.tick(delta)
	watch.tick(delta)
	shower.tick(delta)
	tracks.tick(delta)
	sound.tick(delta,daylight,front,rain,wetness)
	grid.tick(delta,clock,weather.age,wind)
	shop.tick(delta,clock,.08+.92*grid.charge,front)


func _process(delta: float) -> void:
	skyline.update_weather(daylight,cloud,rain,wetness,wind,flash)
	hands.tick(self,delta)


func moisture_at(point: Vector3) -> float:
	var r2 := point.x*point.x+point.z*point.z
	if wetness<.0001 or r2>=60.*60.:
		return 0.
	var drift: Vector2 = skyline.coatings.last_drift
	if not drift.is_finite():
		drift = Vector2(wind.x,wind.z)*.021
	return wetness*skyline.exposure_at(point,drift)*(1.-smoothstep(52.*52.,60.*60.,r2))
