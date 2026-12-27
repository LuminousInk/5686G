extends RefCounted

var game
var dealer: StaticBody3D
var camera := Camera3D.new()
var eyes := PhantomCamera3D.new()
var portrait := PhantomCamera3D.new()
var dialogue: DialogueResource
var active := false
var glow := OmniLight3D.new()
var replies := []
var generation := 0


func _init(session) -> void:
	game = session
	var zone = game.get_parent()
	zone.spawn("Dealer",Vector3(-12,1,-13),CapsuleMesh.new(),Color("645167"),CapsuleShape3D.new())
	dealer = zone.get_node("Dealer")
	var people: Dictionary = game.data("characters/yard")
	for body in [dealer,zone.get_node("Ticket")]:
		var root := Visuals.pivot(body,"VisualRoot",Vector3.DOWN*body.position.y)
		root.set_meta("profile",SkeletonProfileHumanoid.new())
		if Visuals.mount(root,people[String(body.name).to_lower()]):
			body.get_node("Mesh").hide()
			preload("res://actors/humanoid.gd").animate(root,"idle")
	var path := ProjectSettings.globalize_path("res://../content/dialogue/yard.dialogue")
	dialogue = Engine.get_singleton("DialogueManager").create_resource_from_text(FileAccess.get_file_as_string(path))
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
		var heading := atan2(eye.x-body.position.x,eye.z-body.position.z)
		game.create_tween().tween_property(figure,"rotation:y",figure.rotation.y+wrapf(heading-figure.rotation.y,-PI,PI),.45).set_trans(Tween.TRANS_SINE)
	var face := Vector3(body.global_position.x,1.42,body.global_position.z)
	var gap := minf(2.1,face.distance_to(eye))
	portrait.global_position = face + face.direction_to(eye)*gap
	# A longer lens from further back keeps the face in proportion.
	portrait.fov = clampf(rad_to_deg(2*atan(.56/maxf(gap,.1))),24,78)
	if not face.is_equal_approx(portrait.global_position):
		# Keep the face above the words.
		portrait.look_at(face+Vector3.DOWN*.12)
	camera.global_transform = game.player.camera.global_transform
	camera.make_current()
	glow.light_energy = .85
	if portrait.priority!=20:
		portrait.priority = 20


func start(title: String) -> bool:
	focus(dealer if title=="dealer" else game.get_parent().get_node("Ticket"))
	active = true
	show_line(title)
	return true


func show_line(key: String) -> void:
	var token := generation
	game.modal = "…"
	replies.clear()
	var state := {"has_lead":"lead_slinger" in game.progress.perks,"veteran":game.progress.level()>=2}
	var line = await dialogue.get_next_dialogue_line(key,[state])
	# Dialogue Manager 3.10.4 stores the owning resource on its own line dictionaries.
	for record in dialogue.lines.values():
		record.erase("resource")
	if token!=generation:
		return
	if not line:
		game.ticket.close()
		return
	game.modal = line.character.to_upper()+"\n\n"+line.text+"\n"
	for response in line.responses:
		if response.is_allowed:
			replies.append(response.next_id)
			game.modal += "\n%d    %s" % [replies.size(),response.text]
	if replies.is_empty():
		game.modal += "\n1    Leave"
		replies.append("")


func choose(index: int) -> bool:
	if index<1 or index>replies.size():
		return false
	var key: String = replies[index-1]
	if key.is_empty() or key=="END":
		game.ticket.close()
	else:
		show_line(key)
	return true


func close() -> void:
	generation += 1
	active = false
	replies.clear()
	if portrait.priority!=0:
		portrait.priority = 0
	# Ease back into the player's eyes, then hand the view over.
	if camera.current:
		var token := generation
		await game.get_tree().create_timer(.38).timeout
		if token==generation:
			game.player.camera.make_current()
