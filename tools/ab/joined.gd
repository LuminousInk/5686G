extends RefCounted
# The same camp twice in the same place: pieces apart, then joined.
class Loose extends "res://first_watch/stage/hardware.gd":
	func weld(_root: Node3D, _loose := []) -> MeshInstance3D:
		return null
var pair := []
var record := ConvoyState.new()


func stand(zone, kit) -> Node3D:
	var camp = preload("res://first_watch/stage/camp.gd").new()
	camp.k = kit
	zone.add_child(camp)
	camp.pitch(null,zone.get_node("Game").data("story/first_watch"),record)
	camp.hide()
	return camp


func look(tree, zone, id: String) -> bool:
	if pair.is_empty():
		pair = [stand(zone,Loose.new()),stand(zone,load("res://first_watch/stage/hardware.gd").new())]
		zone.get_node("Ticket").hide()
	var views := {"fire":[[-10.4,-17.9],[-10.45,-21.31],.4],"spawn":[[-11.64,-25.9],[-11.5,-20],1.2],"tent":[[-11.55,-23.6],[-11.4,-27],.9],"bench":[[-7.2,-18.4],[-10.6,-21.6],.6],
		"truck":[[-13.6,-18.3],[-17.2,-21.4],.8],"pickup":[[-2.4,-22.4],[-5.3,-26.5],.7],"wide":[[-2,-13],[-12,-23],.8],"bunks":[[-6.2,-23.6],[-8.3,-26.5],.9],"wall":[[-7.4,-17.8],[-9.1,-14.8],.6],"still":[[-4.4,-21.6],[-2.5,-24.3],.7]}
	var done: bool = id.begins_with("done_")
	var view = views.get(id.trim_prefix("done_"))
	if view==null:
		return false
	record.fixed = ConvoyState.COSTS.keys() if done else []
	for camp in pair:
		camp.sync(record)
	tree.camera.fov = 70
	tree.camera.position = Vector3(view[0][0],1.63,view[0][1])
	tree.camera.look_at(Vector3(view[1][0],view[2],view[1][1]))
	zone.get_node("Player").global_position = Vector3(view[0][0],0.03,view[0][1])
	return true


func set_on(_tree, _zone, on: bool) -> void:
	pair[0].visible = not on
	pair[1].visible = on
