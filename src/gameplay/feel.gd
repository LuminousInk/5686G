class_name Feel
extends Resource

# Every feel number in one place. Defaults ship in content/weapons/feel.json; F8 edits and saves a local copy.
const FILE := "user://feel.json"
@export_range(0,2.5,.05) var recoil := 1.0
@export_range(0,2.5,.05) var climb := 1.0
@export_range(0,2.5,.05) var roll := 1.0
@export_range(0,2.5,.05) var sway := 1.0
@export_range(0,2.5,.05) var bob := 1.0
@export_range(0,2,.05) var trauma := 1.0
@export_range(30,75,1) var ads_fov := 54.0
@export_range(5,30,.5) var ads_speed := 15.0
@export_range(0,3,.05) var bloom := 1.0
@export_range(0,2,.05) var flinch := 1.0
@export_range(-24,12,.5) var sfx_gain := 0.0
@export_range(0,.2,.01) var pitch_jitter := .06
static var live := Feel.new()
static var guns := {}
static var words := {}
static var shipped := {}


static func start(game) -> void:
	var spec: Dictionary = game.data("weapons/feel")
	game.add_child(game.sounds)
	game.add_child(game.shake)
	GameSettings.start()
	guns = spec.weapons
	words = spec.surfaces
	shipped = spec.tuning
	live = Feel.new()
	live.adopt(shipped)
	if DisplayServer.get_name()!="headless" and FileAccess.file_exists(FILE):
		var saved = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if saved is Dictionary:
			live.adopt(saved)


# Name, low, high and step of each slider.
static func sliders() -> Array:
	var rows := []
	for item in live.get_property_list():
		if item.hint==PROPERTY_HINT_RANGE and item.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var span: PackedStringArray = item.hint_string.split(",")
			rows.append([item.name,float(span[0]),float(span[1]),float(span[2])])
	return rows


func adopt(values: Dictionary) -> void:
	for row in sliders():
		var value = values.get(row[0])
		if value is float or value is int:
			set(row[0],clampf(value,row[1],row[2]))


func save() -> bool:
	var values := {}
	for row in sliders():
		values[row[0]] = get(row[0])
	var file := FileAccess.open(FILE,FileAccess.WRITE)
	if not file:
		return false
	file.store_string(JSON.stringify(values,"  "))
	return file.get_error()==OK


static func jitter() -> float:
	return randf_range(1-live.pitch_jitter,1+live.pitch_jitter)


# What a shot struck, from the actor, its asset tag or the collider name.
static func surface(body: Object) -> String:
	if body==null:
		return ""
	if body.has_meta("road"):
		return "metal"
	# Armour says which side of it was hit.
	if body.has_meta("struck_as"):
		return body.get_meta("struck_as")
	if body.has_meta("enemy"):
		var kind := String(body.get_meta("enemy"))
		return "metal" if "bot" in kind or kind=="heavy" else "ichor" if "ghoul" in kind or "mutant" in kind or "claw" in kind or Creatures.FORMS.has(kind) and kind!="heavy" else "blood"
	if body.is_class("Terrain3D"):
		return "dirt"
	var text := (String(body.get_meta("asset_tag",""))+" "+String(body.get_meta("piece",""))+" "+String(body.name if body is Node else "")).to_lower()
	if "roundhousebays" in text:
		return "brick"
	if "pavement" in text:
		return "stone"
	if body is VehicleBody3D:
		return "metal"
	for kind in words:
		for word in words[kind]:
			if word in text:
				return kind
	return "stone"


# Exact damped spring back to rest. Stable however long the frame was.
static func spring(state: Vector2, stiffness: float, damping: float, delta: float) -> Vector2:
	var half := damping*.5
	var omega := sqrt(maxf(.01,stiffness-half*half))
	var fade := exp(-half*delta)
	var cosine := cos(omega*delta)
	var sine := sin(omega*delta)/omega
	return Vector2(fade*(state.x*cosine+(state.y+half*state.x)*sine),fade*(state.y*cosine-(half*state.y+stiffness*state.x)*sine))
