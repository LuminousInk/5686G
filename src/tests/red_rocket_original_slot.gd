extends SceneTree

# Public fixture: exercise the actual pre-fetched visual path with a tiny
# in-memory test shape. No owner models, imported files or scene edits.
const Resolver = preload("res://world/asset_tag_resolver.gd")
const Comanche = preload("res://world/comanche.gd")
const Content = preload("res://content_path.gd")
const SLOT := "res://archive/landmark/red_rocket.glb"
const RAW := "res://assets/archive/LS-E4904FCDBD.glb"
const FULL := {
	"f1dcaf/beam":2, "459594/beam":7, "ed3926/beam":2,
	"292925/beam":8, "af582e/beam":26, "ffbc58/beam":8,
	"ed3926/tube":6, "f1dcaf/tube":3,
}
const EXTENSION := {
	"ed3926/beam":1, "f1dcaf/beam":1, "ffbc58/beam":5,
	"292925/beam":4, "ed3926/tube":6, "f1dcaf/tube":3, "af582e/beam":2,
}
const TONES := ["ed3926","f1dcaf","292925","459594","af582e","ffbc58"]
const POSTS := [Vector3(-10,2.8,12),Vector3(6,2.8,12)]
const BODY_SIZE := Vector3(17,6,10)
const POST_SIZE := Vector3(2.4,5,.48)
var failures := 0
var checks := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("RED_ROCKET_FAIL ",label)


func test_shape() -> PackedScene:
	var fixture := Node3D.new()
	fixture.name = "PublicTestShell"
	var mesh := MeshInstance3D.new()
	mesh.name = "Shell"
	var cube := BoxMesh.new()
	cube.size = Vector3(4,2,3)
	mesh.mesh = cube
	mesh.position.y = 1
	fixture.add_child(mesh)
	mesh.owner = fixture
	var scene := PackedScene.new()
	check(scene.pack(fixture)==OK,"pack test-only shell")
	fixture.free()
	return scene


func empty_body() -> StaticBody3D:
	var body := StaticBody3D.new()
	var visual := Node3D.new()
	visual.name = "VisualRoot"
	body.add_child(visual)
	return body


# A headless renderer does not expose reliable GPU instance transforms.
# Assert every exact CPU extension pose against the unchanged fallback
# tail, and explicitly pin the most visible awning transform.
func check_poses() -> void:
	var full := empty_body()
	var detail := empty_body()
	var original := Comanche.new()
	var extension := Comanche.new()
	original.dress(full,"landmark.red_rocket")
	extension.dress_station_extension(detail)
	check(extension.groups.size()==EXTENSION.size(),"extension group roster")
	for key: String in EXTENSION:
		if not extension.groups.has(key) or not original.groups.has(key):
			check(false,"missing exact batch "+key)
			continue
		var add: Array = extension.groups[key].poses
		var all: Array = original.groups[key].poses
		check(add.size()==EXTENSION[key] and all.size()==FULL[key],"exact CPU count "+key)
		if all.size()<add.size():
			continue
		for i in add.size():
			check(add[i].is_equal_approx(all[all.size()-add.size()+i]),"unchanged CPU pose "+key)
	var awning := Transform3D(Basis(Vector3.BACK,deg_to_rad(-5.))*Basis.from_scale(Vector3(23,.61,12)),Vector3(-2,5.65,10))
	if extension.groups.has("ed3926/beam") and not extension.groups["ed3926/beam"].poses.is_empty():
		check(extension.groups["ed3926/beam"].poses[0].is_equal_approx(awning),"original awning transform")
	else:
		check(false,"missing awning")
	full.free()
	detail.free()


func check_visuals(body: Node3D, expected: Dictionary, has_shell: bool, faction: bool, old_sign: bool) -> void:
	var visual := body.get_node("VisualRoot")
	var counts := {}
	var labels := {}
	var palette := Comanche.new()
	for part in visual.get_children():
		if part is Label3D:
			check(not labels.has(part.text),"duplicate label "+part.text)
			labels[part.text] = part.position
		elif part is MultiMeshInstance3D:
			var tone := ""
			for candidate: String in TONES:
				if part.material_override==palette.paint(candidate):
					tone = candidate
					break
			var key := tone+("/tube" if part.multimesh.mesh is CylinderMesh else "/beam")
			check(not tone.is_empty() and not counts.has(key),"one original batch "+key)
			counts[key] = part.multimesh.instance_count
			check(is_equal_approx(part.visibility_range_end,320.),"existing batch range "+key)
	check(counts==expected,"published original batch counts "+str(counts))
	check(visual.has_node("PublicTestShell")==has_shell,"fixture shell presence")
	check(labels.size()==int(faction)+int(old_sign),"exact label count")
	if faction:
		check(labels.get("ASPHALT COMANCHES",Vector3.INF).is_equal_approx(Vector3(-1.5,5.74,16.12)),"faction branding position")
	if old_sign:
		check(labels.get("R E D   R O C K E T",Vector3.INF).is_equal_approx(Vector3(0,6.7,5.04)),"fallback station sign")


func check_colliders(body: StaticBody3D, posts: bool) -> void:
	var shapes := body.find_children("*","CollisionShape3D",false,false)
	check(shapes.size()==(3 if posts else 1),"exact original collision count")
	var expected := {Vector3(0,3,0):BODY_SIZE}
	if posts:
		for pos: Vector3 in POSTS:
			expected[pos] = POST_SIZE
	for shape: CollisionShape3D in shapes:
		check(not shape.disabled and shape.shape is BoxShape3D,"enabled original box")
		var size := shape.shape as BoxShape3D
		if not size:
			continue
		check(expected.get(shape.position,Vector3.INF).is_equal_approx(size.size),"original box transform")
		check(shape.basis.is_equal_approx(Basis.IDENTITY),"original box basis")
		expected.erase(shape.position)
	check(expected.is_empty(),"all intended boxes found")


func check_contacts(body: StaticBody3D, posts: bool) -> void:
	# A real native world query, with each fixture attached separately.
	root.add_child(body)
	await physics_frame
	await physics_frame
	var space := body.get_world_3d().direct_space_state
	var positions := [Vector3(0,6,0)]
	if posts:
		for pos: Vector3 in POSTS:
			positions.append(Vector3(pos.x,pos.y+POST_SIZE.y*.5,pos.z))
	for top: Vector3 in positions:
		var query := PhysicsRayQueryParameters3D.create(top+Vector3.UP*3,top-Vector3.UP)
		var hit := space.intersect_ray(query)
		check(not hit.is_empty() and hit.get("collider")==body and hit.get("position",Vector3.INF).distance_to(top)<.002,"native collision top "+str(top))
	body.free()
	await physics_frame


func run() -> void:
	var zone: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Content.file("zones/nukees.json")))
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Content.file("assets/archive_manifest.json")))
	var item: Dictionary = {}
	for row: Dictionary in zone.objects:
		if row.instance_id=="nukees_red_rocket_132":
			item = row.duplicate(true)
			break
	if item.is_empty():
		check(false,"existing station role")
		quit(1)
		return
	check(item.asset_tag=="landmark.red_rocket" and item.mesh_path==RAW and manifest.slots[item.archive_key].mesh_path==SLOT,"unchanged shared source and dedicated slot")
	var p: Array = item.transform.pos
	var s: Array = item.transform.scale
	check(p.size()==3 and s.size()==3 and Vector3(float(p[0]),float(p[1]),float(p[2]))==Vector3(26,0,-54) and float(item.transform.rot_y)==0. and Vector3(float(s[0]),float(s[1]),float(s[2]))==Vector3.ONE,"unchanged authored site")
	var resolver = Resolver.new(manifest)
	var fixture := test_shape()
	check_poses()

	item.resolved = ""
	var fallback := resolver.create(item) as StaticBody3D
	check(fallback.get_meta("placeholder_pending") and fallback.get_meta("resolved_path")=="" ,"fallback provenance")
	check_visuals(fallback,FULL,false,true,true)
	check_colliders(fallback,true)
	await check_contacts(fallback,true)

	# Existing streamed prefetch fields exercise the mounted branch without
	# pretending the public fixture is downloaded original art.
	item.resolved = SLOT
	item.prefetched = fixture
	var mounted := resolver.create(item) as StaticBody3D
	check(not mounted.get_meta("placeholder_pending") and mounted.get_meta("resolved_path")==SLOT,"explicit slot provenance")
	check(mounted.get_meta("instance_id")==item.instance_id,"existing instance identity")
	check_visuals(mounted,EXTENSION,true,true,false)
	check_colliders(mounted,true)
	await check_contacts(mounted,true)

	# A different legacy/raw path must not silently receive the new adapter.
	item.resolved = RAW
	var other := resolver.create(item) as StaticBody3D
	check_visuals(other,{},true,false,false)
	check_colliders(other,false)
	other.free()
	print("RED_ROCKET_SOURCE_FIXTURE checks=",checks," failures=",failures,"; public test shape only, no private assets")
	quit(1 if failures else 0)
