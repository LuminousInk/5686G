extends RefCounted

# One conversation at a time with anybody. Words come from content/story/talk, one file per person.
var game
var dealer: StaticBody3D
var camera := Camera3D.new()
var eyes := PhantomCamera3D.new()
var portrait := PhantomCamera3D.new()
var active := false
var glow := OmniLight3D.new()
var replies := []
var generation := 0
# Identity of the actual pending/painted line, including repeated text.
var line_revision := 0
var books := {}
var book: DialogueResource
var speaker: Node3D
var who := ""


func _init(session) -> void:
	game = session
	var zone = game.get_parent()
	zone.spawn("Dealer",Vector3(-12,1,-13),CapsuleMesh.new(),Color("645167"),CapsuleShape3D.new())
	dealer = zone.get_node("Dealer")
	var people: Dictionary = game.data("characters/yard")
	var cast: Dictionary = game.data("characters/people").people
	for body in [dealer,zone.get_node("Ticket")]:
		var id := String(body.name).to_lower()
		body.set_meta("person",id)
		var root := Visuals.pivot(body,"VisualRoot",Vector3.DOWN*body.position.y)
		root.set_meta("profile",SkeletonProfileHumanoid.new())
		var model := Visuals.mount(root,cast.get({"ticket":"foreman","dealer":"dealer"}[id],{}))
		if not model:
			root.rotation.y = PI # Legacy b660 yard-model resting yaw.
			model = Visuals.mount(root,people.get(id,{}))
		if model:
			body.get_node("Mesh").hide()
			preload("res://actors/humanoid.gd").animate(root,"idle")
	camera.fov = game.player.camera.fov
	game.add_child(camera)
	camera.add_child(PhantomCameraHost.new())
	eyes.priority = 10
	eyes.tween_on_load = false
	eyes.fov = camera.fov
	for shot in [portrait,eyes]:
		shot.tween_resource = PhantomCameraTween.new()
		shot.tween_resource.duration = .34
		shot.tween_resource.transition = PhantomCameraTween.TransitionType.SINE
	game.player.camera.add_child(eyes)
	game.add_child(portrait)
	glow.light_color = Color("f4ece2")
	glow.omni_range = 3.2
	glow.light_specular = .3
	glow.light_cull_mask = Visuals.BOUNCED
	glow.position = Vector3(-.7,.45,.1)
	glow.light_energy = 0
	portrait.add_child(glow)


func focus(body: Node3D) -> void:
	var eye: Vector3 = game.player.camera.global_position
	# Turn the speaker to whoever is talking to them.
	var figure: Node3D = body.get_node_or_null("VisualRoot")
	if figure:
		var heading := atan2(eye.x-body.global_position.x,eye.z-body.global_position.z)-body.global_rotation.y
		game.create_tween().tween_property(figure,"rotation:y",figure.rotation.y+wrapf(heading-figure.rotation.y,-PI,PI),.45).set_trans(Tween.TRANS_SINE)
	var foot: float = figure.global_position.y if figure else body.global_position.y
	var face := Vector3(body.global_position.x,foot+float(body.get_meta("eyes",1.42)),body.global_position.z)
	var gap := minf(2.1,face.distance_to(eye))
	portrait.global_position = face + face.direction_to(eye)*gap
	# A longer lens from further back keeps the face in proportion.
	portrait.fov = clampf(rad_to_deg(2*atan(.56/maxf(gap,.1))),24,78)
	if not face.is_equal_approx(portrait.global_position):
		# Keep the face above the words.
		portrait.look_at(face+Vector3.DOWN*.12)
	camera.global_transform = game.player.camera.global_transform
	set_lens(gap)
	camera.make_current()
	glow.light_energy = .85
	if portrait.priority!=20:
		portrait.priority = 20


# Keep the PhantomCamera framing. A Physical override would also drive FOV.
# Match the active environment's exposure and put only the background out
# of focus. The first-person and vehicle cameras never share this resource.
func set_lens(gap: float) -> void:
	camera.attributes = null
	if GameSettings.book.quality<2 or RenderingServer.get_current_rendering_method()!="forward_plus":
		return
	var source: CameraAttributes = game.get_parent().get_node("Sky").camera_attributes
	if game.corridor and game.corridor.daylight:
		source = game.corridor.daylight.camera_attributes
	var lens: CameraAttributesPractical
	if source is CameraAttributesPractical:
		lens = source.duplicate()
	elif source is CameraAttributesPhysical:
		lens = CameraAttributesPractical.new()
		lens.exposure_sensitivity = source.exposure_sensitivity
		lens.exposure_multiplier = source.exposure_multiplier
		lens.auto_exposure_enabled = source.auto_exposure_enabled
		lens.auto_exposure_scale = source.auto_exposure_scale
		lens.auto_exposure_speed = source.auto_exposure_speed
		# Practical limits are sensitivity, Physical limits are EV100.
		lens.auto_exposure_min_sensitivity = 100.*pow(2.,source.auto_exposure_min_exposure_value)
		lens.auto_exposure_max_sensitivity = 100.*pow(2.,source.auto_exposure_max_exposure_value)
	else:
		return
	lens.dof_blur_far_enabled = true
	lens.dof_blur_far_distance = gap+.44
	lens.dof_blur_far_transition = 4.5
	lens.dof_blur_amount = 0.
	camera.attributes = lens
	# Wait through the dolly so the actor stays sharp during the cut-in.
	camera.create_tween().tween_property(lens,"dof_blur_amount",.145,.22).set_delay(.26)


func open_book(id: String) -> DialogueResource:
	if not books.has(id):
		var path: String = preload("res://content_path.gd").file("story/talk/%s.dialogue" % id)
		if not FileAccess.file_exists(path):
			return null
		books[id] = Engine.get_singleton("DialogueManager").create_resource_from_text(FileAccess.get_file_as_string(path))
	return books[id]


func start(id: String, body: Node3D = null, title := "start") -> bool:
	var next_speaker: Node3D = body if body else game.people.find(id)
	var next_book := open_book(id)
	if not next_book or not next_speaker:
		return false
	if is_instance_valid(speaker) and speaker!=next_speaker and speaker.has_method("listen"):
		speaker.listen(false)
	speaker = next_speaker
	book = next_book
	who = id
	focus(speaker)
	active = true
	generation += 1
	game.player.move(Vector2.ZERO)
	if speaker.has_method("listen"):
		speaker.listen(true)
	game.modal = "…"
	show_line(title)
	return true


func show_line(key: String) -> void:
	line_revision += 1
	var token := generation
	replies.clear()
	var source_book := book
	var line = await source_book.get_next_dialogue_line(key,[{"story":game.story}])
	# Dialogue Manager 3.10.4 stores the owning resource on its own line dictionaries.
	for record in source_book.lines.values():
		record.erase("resource")
	# A line may have opened the shop or started a fight.
	if token!=generation or not active:
		return
	if not line:
		finish()
		return
	var speaking: String = line.character
	# The shared settler book supplies lines, not a replacement identity.
	if speaking=="Settler" and speaker is Person and speaker.spec.get("settler",false):
		speaking = String(speaker.spec.name)
	game.modal = speaking.to_upper()+"\n\n"+line.text+"\n"
	if speaker.has_method("gesture"):
		speaker.gesture(speaking,line.tags)
	for response in line.responses:
		if response.is_allowed:
			replies.append(response.next_id)
			game.modal += "\n%d    %s" % [replies.size(),response.text]
	# Nothing to answer: the next line waits for a tap.
	if replies.is_empty():
		replies.append(line.next_id)


func choose(index: int) -> bool:
	if index<1 or index>replies.size():
		return false
	var key: String = replies[index-1]
	if key.is_empty() or key.begins_with("END") or key.begins_with("end"):
		finish()
	else:
		show_line(key)
	return true


# The talk ran out, unless it handed over to the shop.
func finish() -> void:
	if game.ticket.shopping:
		close()
	else:
		game.ticket.close()


func close() -> void:
	generation += 1
	active = false
	glow.light_energy = 0
	camera.attributes = null
	replies.clear()
	if is_instance_valid(speaker) and speaker.has_method("listen"):
		speaker.listen(false)
	if portrait.priority!=0:
		portrait.priority = 0
	# Ease back into the player's eyes, then hand the view over.
	if camera.current:
		var token := generation
		await game.get_tree().create_timer(.38).timeout
		if token==generation:
			game.player.camera.make_current()
