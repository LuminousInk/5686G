extends Node3D

# Detached optional current-source bridge. It never replaces the current yard,
# rails, weather node, opening director, character/weapon assets or save schema.
# Actual source/asset closure, collision route and normal input require native
# proof before this can be attached by a current campaign entry point.
const GridEffects := preload("res://afterstorm/audio/grid_effects_current.gd")
const SERVICE := "res://afterstorm/power/service_current.gd"
const WATCH := "res://afterstorm/power/watch_current.gd"
const REQUIRED := [
	"res://afterstorm/workshop/breaker.gltf",
	"res://afterstorm/workshop/semaphore.gltf",
	"res://afterstorm/workshop/bell.gltf",
	"res://afterstorm/workshop/arrester.gltf",
	"res://afterstorm/workshop/whistle.gltf",
	"res://afterstorm/workshop/plates.png",
	"res://afterstorm/weather/outflow.png",
]
var game
var weather
var skyline
var grid
var watch
var clock := 0.
var intro_ready := false
var daylight := 1.
var cloud := 0.
var wind := Vector3.ZERO

# No secondary storm or changed authored timing. The line test uses the
# current real Weather clock and never steals a scheduled story storm.
class ExistingStorm:
	var game
	func _init(session) -> void:
		game = session
	func active() -> bool:
		return game.storm != null and game.storm.phase != Weather.Phase.CALM
	func begin() -> bool:
		if not game.storm:return false
		# Join the actual current front; do not restart it, disarm its raid or
		# alter its clock. A line test can use the first authored storm.
		if active():
			if game.storm.phase in [Weather.Phase.FAR,Weather.Phase.NEAR,Weather.Phase.INSIDE]:
				return true
			game.notify("The front is clearing. Wait for calm.")
			return false
		# Current Weather marks haboob_waybill on arrival. An early optional
		# front must never consume the campaign's future storm receipt.
		if game.storm.owed>=0. or not game.story.has(Weather.MARK):
			game.notify("Line test follows the campaign storm. Check these posts when the front arrives.")
			return false
		if not game.storm.free_moment():return false
		return game.storm.begin(Weather.LEAD,false)

# Preserve the original pendant anchor order/formula without activating the
# old Skyline's yard replacements, material overrides or atmospheric rig.
# Bind to the actual existing current lighting rig, never a fake scene.
class ExistingYardLights:
	var rig
	var pendants := PackedVector3Array()
	var lights: Array[OmniLight3D] = []
	var power_progress := 0.
	func _init(parent: Node3D,session) -> void:
		rig = session.get_parent().lighting
		var yard: Dictionary = session.data("zones/roundhouse_greybox").yard
		var order := [2,3,1,4,0,5,6,7,8]
		pendants.resize(order.size())
		for i in yard.angles.size():
			var slot := order.find(i)
			if slot<0:continue
			var axis := Vector3.FORWARD.rotated(Vector3.UP,-deg_to_rad(float(yard.angles[i])))
			var apex: Vector3 = axis*(float(yard.front)-.75)+Vector3.UP*6.09
			var shade := apex-Vector3.UP*(1.06+.16*sin(4.2*slot))
			var socket := shade-Vector3.UP*.14
			pendants[slot]=socket-Vector3.UP*.105
		for slot in pendants.size():
			var lamp := OmniLight3D.new()
			lamp.name="AfterstormPendant%d" % (slot+1)
			lamp.position=pendants[slot]-Vector3.UP*.17
			lamp.light_color=Color("ffbf79")
			lamp.omni_range=5.7
			lamp.omni_attenuation=1.44
			lamp.light_specular=.69
			lamp.light_volumetric_fog_energy=.46
			lamp.light_indirect_energy=0.
			lamp.hide()
			lights.append(lamp)
			parent.add_child(lamp)
	func tick() -> void:
		for i in lights.size():
			var on := smoothstep(0.,.39,power_progress*lights.size()-i)
			lights[i].visible=on>.01
			lights[i].light_energy=on*10.

static func source_available() -> bool:
	if not ResourceLoader.exists(SERVICE,"GDScript"):
		return false
	for path in REQUIRED:
		if not ResourceLoader.exists(path,"PackedScene" if path.ends_with(".gltf") else "Texture2D"):
			return false
	return true

# Call only on an already-approved asset-exact private candidate, after the
# existing current game Session is initialized. No default startup hook.
func setup(session,exact_asset_closure_verified: bool,route_geometry_verified: bool) -> bool:
	if not route_geometry_verified or not exact_asset_closure_verified or not source_available() or not session.storm or not session.score or not session.score.bank:
		return false
	var yard: Dictionary=session.data("zones/roundhouse_greybox").yard
	if yard.angles.size()!=9 or not session.get_parent().lighting:
		return false
	# Never replace the seven original current cues; require real stream
	# availability before adding the narrowly scoped new three.
	for cue in ["bell.big","siren.raid","train.whistle","train.horn_far","steam.hiss","alarm.short","machine.press"]:
		if not session.score.bank.has(cue):return false
		var entry: Dictionary=session.score.bank.sounds[cue]
		for path in entry.get("files",[]):
			if not ResourceLoader.exists(path,"AudioStream"):return false
	if not GridEffects.install(session.score.bank):return false
	game=session
	name="AfterstormServiceBridge"
	weather=ExistingStorm.new(game)
	skyline=ExistingYardLights.new(self,game)
	grid=load(SERVICE).new()
	add_child(grid)
	grid.setup(game)
	# Directional accessories have a separate actual current placement gate.
	# Service/No.6 and ordinary E remain independent of unresolved bell support.
	return true


# No ordinary startup/Interact caller. Only a reviewed current-source native
# placement acceptance may explicitly opt in; no floating legacy mounts.
func mount_directional_watch(actual_all_mounts_verified: bool) -> bool:
	if not actual_all_mounts_verified or OS.get_environment("LONESTAR_AFTERSTORM_DIRECTIONAL_WATCH")!="1" or not is_instance_valid(grid):
		return false
	if is_instance_valid(watch):return true
	if not ResourceLoader.exists(WATCH,"GDScript"):return false
	watch=load(WATCH).new()
	add_child(watch)
	watch.setup(self)
	return true

# The current First Watch/Director owns when it is safe to expose the optional
# line test. This flag is not a quest mark or substitute intro state.
func allow_after_intro(value: bool) -> void:
	intro_ready=value

func request() -> bool:
	if not intro_ready or not is_instance_valid(grid) or game.news.reading() or not game.modal.is_empty() or game.hp<=0:
		return false
	return grid.request()

func focus_breaker(body: Node) -> String:
	if not intro_ready or not is_instance_valid(grid) or not body or not body.has_meta("afterstorm_circuit"):
		return ""
	if not grid.boxes.has(body):
		return ""
	return body.label()

func use_breaker(body: Node) -> bool:
	if focus_breaker(body).is_empty() or game.hp<=0 or not game.modal.is_empty():
		return false
	return body.throw_lever()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(grid):return
	clock+=delta
	if grid.engaged and (not Thumbs.in_yard(game) or not weather.active()):
		grid.remember("restored")
		return
	# Only the stationary steam effect reads these current environment values.
	var now: Array = game.director.hours.now
	daylight=1.-.8*float(now[8]) if now.size()>8 else 1.
	cloud=clampf(game.storm.dust,0.,1.)
	wind=Vector3(Weather.HEADING.x,0,Weather.HEADING.y)*game.storm.wind
	grid.tick(delta,clock,game.storm.clock,wind)
	skyline.tick()
	if is_instance_valid(watch):watch.tick(delta)
