extends "res://world/look/place_look.gd"
# The Circuit of the Americas, as the Asphalt Comanches run it: a death race on old tarmac, under hot late light and tyre smoke.


func _init() -> void:
	sector = "cota"
	middle = Vector2(692,3738)
	sky_map = "sky_late"
	sun = Vector3(.94,.68,.40)
	cast = Vector3(1.04,.98,.86)
	under = Vector3(.030,.012,.002)
	exposure = 1.7
	saturation = .98
	haze = [Color(.72,.62,.48),.0020]
	bare = true
	lush = 1.5
	soot = .8
	burn = Vector3(1.04,.97,.88)
	if phone:
		haze = [Color(.74,.64,.50),.0010]
		phone_sun = [Color(1.,.90,.74),.64]
	way = ["earth",-6.,0.]	# the track is the way here, and the works lay it
	spread = Vector2(140,200)
	lane = Vector2(-112,4)
	road = true
	sow = Rect2(-110,-60,200,122)
	wanted.append_array(["plaster_a","plaster_n","daub"])
	works_kit = "res://world/look/maps/race.glb"
	also_kit = "res://world/look/maps/road.glb"


# Where a body can stand out of the wind: behind the stands, in the pits, by the barriers.
func shelter() -> Array:
	return [Vector2(-32,-58),Vector2(-6,-58),Vector2(20,-58),Vector2(46,-58),Vector2(4,-20),Vector2(18,-20),Vector2(-60,26),Vector2(-28,58),Vector2(10,58),Vector2(84,10),Vector2(-88,18)]


func hold() -> Node3D:
	var works := preload("res://world/look/cota_works.gd").new()
	works.build(relief,maps,kit,also)
	mounted.add_child(works)
	works.global_transform = Transform3D(Basis.IDENTITY,works.origin)
	works.pave(relief,maps,burn)
	var stands := 0
	for slot: Node in mounted.get_children():
		match slot.get_meta("asset_tag",""):
			"landmark.race_grandstand":
				works.stand_for("seats_"+["a","b","c","d"][roundi((slot.global_position.x-660.)/26.)],kit,slot,420.)
			"landmark.race_track":
				# One ribbon lies where the loose tiles were.
				for part: GeometryInstance3D in slot.find_children("*","GeometryInstance3D",true,false):
					part.visibility_range_begin = works.FAR
			"prop.tire_barrier":
				works.stand_for("stack_a" if stands%2==0 else "stack_b",kit,slot,120.)
				stands += 1
			"prop.scrap_ramp":
				works.stand_for("ramp",kit,slot,160.)
	return works
