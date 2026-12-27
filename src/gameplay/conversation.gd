extends RefCounted

var game
var dealer: StaticBody3D
var camera := Camera3D.new()
var eyes := PhantomCamera3D.new()
var portrait := PhantomCamera3D.new()
var dialogue: DialogueResource
var active := false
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
		root.rotation.y = PI
		root.set_meta("profile",SkeletonProfileHumanoid.new())
		if Visuals.mount(root,people[String(body.name).to_lower()]):
			body.get_node("Mesh").hide()
			# Face the entrance while preserving the +Z/VisualRoot contract.
			var toward: Vector3=Vector3(-3,0,11)-body.position
			body.rotation.y=atan2(-toward.x,-toward.z)
			preload("res://actors/humanoid.gd").animate(root,"idle")
	var path := ProjectSettings.globalize_path("res://../content/dialogue/yard.dialogue")
	dialogue = Engine.get_singleton("DialogueManager").create_resource_from_text(FileAccess.get_file_as_string(path))
	camera.fov = game.player.camera.fov
	game.add_child(camera)
	camera.add_child(PhantomCameraHost.new())
	eyes.priority = 10
	eyes.tween_on_load = false
	portrait.tween_resource.duration = .32
	portrait.tween_resource.transition = PhantomCameraTween.TransitionType.SINE
	game.player.camera.add_child(eyes)
	game.add_child(portrait)


func focus(body: Node3D) -> void:
	var eye: Vector3 = game.player.camera.global_position
	var face := body.global_position + Vector3.UP*.55
	portrait.global_position = face + face.direction_to(eye)*minf(1.45,face.distance_to(eye))
	if not face.is_equal_approx(portrait.global_position):
		portrait.look_at(face)
	camera.global_transform = game.player.camera.global_transform
	camera.make_current()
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
	if camera.current:
		game.player.camera.make_current()
