extends "res://world/look/place_look.gd"
# The Fort Worth Stockyards, as the Half-Life Syndicate holds it.


func _init() -> void:
	sector = "stockyards"
	middle = Vector2(-2614,-5923)
	wanted.append_array(["brick_a","brick_n","daub"])


func shelter() -> Array:
	return [Vector2(-14,11),Vector2(14,11),Vector2(-17,2),Vector2(17,2),Vector2(-17,19),Vector2(17,19)]


func hold() -> Node3D:
	var works := preload("res://world/look/raider_gate.gd").new()
	works.build(relief,maps,kit)
	mounted.add_child(works)
	works.global_transform = Transform3D(Basis.IDENTITY,works.origin)
	return works
