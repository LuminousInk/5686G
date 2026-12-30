extends RefCounted

# Connected only in the playable depot. The base scene, isolated tests and
# archive characters do not need a weather service to keep their schedules.
const Reflex = preload("res://afterstorm/cast/reflex.gd")
var people
var storm
var strikes := 0
var next := 0.
var soaking := false


static func line(actor: Node3D, words: String) -> void:
	var body := actor.get_node_or_null("VisualRoot")
	if body and body.has_meta("expression"):
		body.get_meta("expression").say(words)


func tick(owner, delta: float) -> void:
	next -= delta
	if not is_instance_valid(storm):
		if next>0:
			return
		next = .5
		people = owner
		storm = owner.game.get_node_or_null("Afterstorm")
		if not storm:
			return
		storm.grid.whistle.connect(_steam)
		storm.grid.contact.connect(_switch)
		strikes = storm.weather.bolt.strikes
	var arc = storm.weather.bolt
	if arc.strikes!=strikes:
		strikes = arc.strikes
		# A flash reaches the face first. Sound has to cross the yard.
		_hear(arc.impact,arc.power,0.,storm.flash>.001)
	if next>0:
		return
	next = .16
	if storm.rain<.01 and storm.wetness<.012 and storm.front<.01 and not soaking:
		return
	soaking = false
	for actor: Node3D in _nearby():
		var visual: Node3D = actor.get_node_or_null("VisualRoot")
		if not visual or not visual.has_meta("expression"):
			continue
		var response := _response(visual.get_meta("expression"))
		var eye: Vector3 = visual.global_position+Vector3.UP*1.6
		var moisture: float = storm.moisture_at(eye)
		var exposure: float = moisture/storm.wetness if storm.wetness>.001 else storm.skyline.exposure_at(eye)
		var shelter := clampf(exposure,0.,1.)
		response.drench(visual,shelter*maxf(storm.rain,.53*storm.front),moisture)
		soaking = soaking or response.drying()


func _nearby() -> Array:
	var result := []
	var session = people.game
	var zone: Node = session.get_parent()
	for actor in people.here.values()+[zone.get_node_or_null("Ticket"),zone.get_node_or_null("Dealer")]:
		if is_instance_valid(actor) and actor.is_visible_in_tree():
			if actor.global_position.distance_squared_to(session.player.global_position)<2500.:
				result.append(actor)
	return result


func _response(face) -> Reflex:
	if not face.response:
		face.response = Reflex.new()
	return face.response


func _steam() -> void:
	# The valve opens on the hiss. The whistle sounds 420 ms later.
	_hear(storm.grid.ENGINE,.68,.42)


func _switch(at: Vector3) -> void:
	_hear(at,.32,0.,false,14.)


func _hear(at: Vector3, amount: float, lag: float, blink := false, reach := 160.) -> void:
	if not is_instance_valid(people):
		return
	for actor: Node3D in _nearby():
		var visual: Node3D = actor.get_node_or_null("VisualRoot")
		if not visual or not visual.has_meta("expression"):
			continue
		var ear := visual.global_position+Vector3.UP*1.61
		var distance := ear.distance_to(at)
		if distance>reach:
			continue
		var face = visual.get_meta("expression")
		var reaction: float = face.rng.randf_range(.075,.145)
		if blink:
			face.blink_at = face.clock+reaction
		var strength := amount*(1.-.82*smoothstep(8.,reach,distance))
		_response(face).hear(at,strength,lag+distance/343.+reaction)
