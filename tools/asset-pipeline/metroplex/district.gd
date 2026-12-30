extends "res://archive/metroplex/blocks.gd"

# X and Z relative to the local travel marker, absolute survey elevation.
# Pads and wedges use the same height lattice as the playable ground.
const CONCRETE := "8d8476"
const BITUMEN := "504a42"
const RUST := "91482e"
const MILK := "f6dfaa"
const PETROL := "24635f"
const AMBER := "fcb74b"
const BEAM := "494844"
@export var posters: Dictionary
@export var shapes: Dictionary
var area := ""
var collision_queue: Array[Array] = []
var style_queue: Array = []
var mesh_queue: Array = []
var started := false


func begin(id: String) -> void:
	area = id
	var metal := ORMMaterial3D.new()
	metal.albedo_texture = preload("res://rendering/materials/iron_color.png")
	metal.normal_enabled = true
	metal.normal_texture = preload("res://rendering/materials/iron_normal.png")
	metal.orm_texture = preload("res://rendering/materials/iron_orm.png")
	metal.vertex_color_use_as_albedo = true
	metal.uv1_triplanar = true
	metal.uv1_world_triplanar = true
	metal.uv1_scale = Vector3.ONE*.52
	masonry.materials["iron"] = metal
	position.y = -get_parent().position.y


func ground(x: float, z: float) -> float:
	return stream.location(area,[x,0,z]).y


func pad(x: float, top: float, z: float, w: float, depth: float, tint := CONCRETE) -> void:
	var low := top-.13
	for u in [-.5,0.,.5]:
		for v in [-.5,0.,.5]:
			low = minf(low,ground(x+u*w,z+v*depth)-.28)
	slab(Vector3(x,(top+low)*.5,z),Vector3(w,top-low,depth),tint)


func footings(pos: Vector3, yaw: float, along := -.564) -> void:
	var axis := Basis(Vector3.UP,deg_to_rad(yaw))
	for side in [-1.,1.]:
		var p := pos+axis*Vector3(along,0,side*3.94)
		var soil := ground(p.x,p.z)
		if soil>p.y+.12:
			continue
		pad(p.x,p.y-.26,p.z,3.48,3.48)
		slab(p-Vector3.UP*.13,Vector3(3.95,.26,3.95),"776857")
		if p.y-soil>2.:
			trim(p-Vector3.UP*.51,Vector3(3.51,.24,3.51),RUST)


# Surveyed module joins are at +/-3.892 and +/-3.897. The supported and
# unsupported tread faces are 14.534 m and 2.535 m above their own bases.
func viaduct(x: float, level: float, z: float, yaw: float, count: int, piers: Array) -> void:
	var start := Vector3(x,level,z)
	var axis := Basis(Vector3.UP,deg_to_rad(yaw))
	for i in count:
		var p := start+axis.x*7.783*i
		if i in piers:
			p.y -= 14.534
			item("pier",p.x,p.y,p.z,yaw)
			footings(p,yaw)
		else:
			item("deck",p.x,p.y-2.535,p.z,yaw)


func broken_span(p: Vector3, yaw: float) -> void:
	var axis := Basis(Vector3.UP,deg_to_rad(yaw))
	var end := p+axis.x*6.138-Vector3.UP*14.534
	item("foot",end.x,end.y,end.z,yaw)
	footings(end,yaw,-2.814)


func turn(p: Vector3, yaw: float) -> void:
	var axis := Basis(Vector3.UP,deg_to_rad(yaw))
	var center := p+axis*Vector3(10.487,-14.539,-3.696)
	item("bend",center.x,center.y,center.z,yaw)
	for at in [Vector3(1.58,0,4.91),Vector3(-.87,0,-1.88)]:
		var footing: Vector3 = center+axis*at
		if ground(footing.x,footing.z)<footing.y+.15:
			pad(footing.x,footing.y,footing.z,4.16,4.16)



# Keep the zone's canonical body, instance ID, salvage verb and delta.
# Only fill a missing visual with a private selection from the same tag.
# The default zone places this pickup on the ground without the pack.
func recovery(part: Node3D, point: Vector3, role: String, tag: String) -> void:
	if part.is_queued_for_deletion() or part.get_meta("ls_tag","")!=tag:
		return
	part.global_position = to_global(point)
	if not part.get_meta("placeholder_pending",false):
		return
	var model: Node3D = models[role].instantiate()
	var geo: MeshInstance3D = model.find_children("*","MeshInstance3D",true,false)[0]
	var bounds := geo.mesh.get_aabb()
	part.get_node("VisualRoot").hide()
	part.add_child(model)
	for child in part.get_children():
		if child is CollisionShape3D:
			var shape := BoxShape3D.new()
			shape.size = bounds.size
			child.shape = shape
			child.position = bounds.get_center()
	part.set_meta("placeholder_pending",false)
	part.set_meta("resolved_path",models[role].resource_path)


# Catwalk dimensions come from its ends. Both deck and handrails collide.
# Cross-members and the paint along the toe board share the steel batch.
func walkboard(a: Vector3, b: Vector3, width: float, rails := true) -> void:
	var axis := (b-a).normalized()
	var edge := axis.cross(Vector3.UP).normalized()
	var tilt := Basis(axis,edge.cross(axis),edge)
	var span := a.distance_to(b)
	var mid := (a+b)*.5
	slab(mid-tilt.y*.072,Vector3(span+.026,.144,width),"cbc4ae",true,"iron",tilt)
	for side in [-1.,1.]:
		var p: Vector3 = mid+edge*side*(width*.5-.065)
		slab(p+tilt.y*.006,Vector3(span,.01,.105),AMBER,false,"iron",tilt)
		if not rails:
			continue
		slab(p+Vector3.UP*.97,Vector3(span,.091,.079),"eaa949",true,"iron",tilt)
		slab(p-Vector3.UP*.208,Vector3(span,.215,.14),RUST,false,"iron",tilt)
		var posts := ceili(span/1.78)
		for i in range(posts+1):
			var post := p+axis*(span*(float(i)/posts-.5))
			trim(post+Vector3.UP*.44,Vector3(.098,1.18,.098),BEAM,"iron")


func bent(x: float, level: float, z: float, soil: float) -> void:
	for u in [-.84,.84]:
		var foot := Vector3(x+u,soil,z)
		var h := level-soil-.33
		slab(foot+Vector3.UP*(h*.5),Vector3(.24,h,.29),"995b43",true,"iron")
		slab(foot+Vector3.UP*.18,Vector3(.57,.36,.61),CONCRETE)
	slab(Vector3(x,level-.245,z),Vector3(2.2,.23,.39),BEAM,true,"iron")


func sidewalk(east: float, z: float, level: float, count: int, yaw: float) -> void:
	# Ground the road edge under the broken units, including their gaps.
	var span := count*6.786
	pad(east-span*.5,level-.165,z,span,2.17,BITUMEN)
	for j in count:
		var key := "spall" if j==count-2 else "curb"
		item(key,east-6.786*(.5+j),level-.226,z,yaw)


# Anchors are outward-facing points on an existing wall or metal sign.
func placard(key: String, anchor: Vector3, height: float, yaw := 0.) -> void:
	var sheet: Texture2D = posters[key]
	var face := QuadMesh.new()
	face.size = Vector2(height*sheet.get_width()/sheet.get_height(),height)
	var print_ink := StandardMaterial3D.new()
	print_ink.albedo_texture = sheet
	print_ink.roughness = .83
	print_ink.normal_enabled = true
	print_ink.normal_texture = preload("res://rendering/materials/iron_normal.png")
	print_ink.normal_scale = .22
	print_ink.albedo_color = Color("e1daca")
	print_ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	print_ink.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	face.material = print_ink
	var board := MeshInstance3D.new()
	board.name = "Print_"+key
	board.mesh = face
	board.rotation_degrees.y = yaw
	board.position = anchor+board.basis.z*.015
	board.visibility_range_end = clampf(height*37.,28.,210.)
	board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(board)


func brace(a: Vector3, b: Vector3, width: float, color: String, solid := true) -> void:
	var axis := a.direction_to(b)
	var side := axis.cross(Vector3.UP).normalized()
	var form := Basis(axis,side.cross(axis),side)
	slab((a+b)*.5,Vector3(a.distance_to(b),width,width),color,solid,"iron",form)


# Stage imported visuals on the ordinary sector queue. Build a detached
# compound before entering Jolt so adding one new sign never recompiles
# every triangle in the entire district.
func item(key: String, x: float, y: float, z: float, yaw := 0., solid := true) -> void:
	super.item(key,x,y,z,yaw,solid and not shapes.has(key))
	if solid and shapes.has(key):
		for shape: Shape3D in shapes[key].get_meta("chunks"):
			add_hit(shape,batches[key].back(),key)


func add_hit(shape: Shape3D, pose: Transform3D, role: String) -> void:
	collision_queue.append([shape,pose,role])


func physics_group() -> void:
	var group := StaticBody3D.new()
	var first: Array = collision_queue.back()
	var limit := 1 if first[0] is ConcavePolygonShape3D else 12
	for n in limit:
		var row: Array = collision_queue.pop_back()
		var hit := CollisionShape3D.new()
		hit.name = row[2]+"_"+str(n)
		hit.shape = row[0]
		hit.transform = row[1]
		group.add_child(hit)
		if collision_queue.is_empty() or collision_queue.back()[0] is ConcavePolygonShape3D:
			break
	add_child(group)


# Godot applies visibility_range_end at the centre of a whole MultiMesh.
# A desk in a second block must not pull the first one out of view.
func show_batch(key: String) -> void:
	var reach := clampf(meshes[key].get_aabb().size.length()*37,44,430)
	var groups: Array = []
	var bounds: Array[AABB] = []
	for pose: Transform3D in batches[key]:
		var box: AABB = pose*meshes[key].get_aabb()
		var slot := -1
		for i in bounds.size():
			if bounds[i].merge(box).size.length()<=reach*.94:
				slot = i
				break
		if slot<0:
			slot = groups.size()
			groups.append([])
			bounds.append(box)
		bounds[slot] = bounds[slot].merge(box)
		groups[slot].append(pose)
	for i in groups.size():
		show_cluster(key,groups[i],reach,"" if i==0 else "_"+str(i))


func show_cluster(key: String, poses: Array, reach: float, suffix: String) -> void:
	var group := MultiMeshInstance3D.new()
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.mesh = meshes[key]
	mesh.instance_count = poses.size()
	for i in mesh.instance_count:
		mesh.set_instance_transform(i,poses[i])
	group.name = key+suffix
	group.set_meta("source_role",key)
	# The dummy driver returns identity for all MultiMesh transforms.
	if DisplayServer.get_name()=="headless":
		group.set_meta("headless_poses",poses)
	group.multimesh = mesh
	group.visibility_range_end = reach
	group.visibility_range_end_margin = 6
	group.lod_bias = .7
	add_child(group)
	if shapes.has(key) and shapes[key].has_meta("cover"):
		block_sight(shapes[key].get_meta("cover"),poses)
	if mesh.mesh.get_aabb().size.length()<1.5:
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif shapes.has(key) and shapes[key].has_meta("sun"):
		var proxy := MultiMeshInstance3D.new()
		var opaque := MultiMesh.new()
		opaque.transform_format = MultiMesh.TRANSFORM_3D
		opaque.mesh = shapes[key].get_meta("sun")
		opaque.instance_count = mesh.instance_count
		for i in opaque.instance_count:
			opaque.set_instance_transform(i,poses[i])
		proxy.multimesh = opaque
		proxy.lod_bias = .48
		proxy.name = "Shadow_"+key+suffix
		proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		proxy.visibility_range_end = minf(group.visibility_range_end,265.)
		proxy.visibility_range_end_margin = 6
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(proxy)


func finish() -> void:
	if not started:
		started = true
		style_queue = masonry.batches.keys()
		mesh_queue = meshes.keys()
	if not collision_queue.is_empty():
		physics_group()
	elif not mesh_queue.is_empty():
		show_batch(mesh_queue.pop_back())
	elif not style_queue.is_empty():
		masonry.add_group(self,"dfw",Vector3.ONE,style_queue.pop_back())
	else:
		done = true
		return
	# Stay ahead of the sector's persistent props and final ready signal.
	stream.steps.push_front(finish)
