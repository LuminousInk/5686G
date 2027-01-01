extends SceneTree

# Detached test-only source maps; invokes real Town.props, TownStreets.height,
# lift, MultiMesh and physics collision. No source assets or campaign profile.
class FlatRelief extends RefCounted:
	func grade(_x: float, _z: float) -> float:
		return 1.25

class ProbeTown extends Town:
	var selected := {}
	func pieces(_file: String) -> Dictionary:
		return selected

var passed := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("TOWNPROPS ", "PASS " if ok else "FAIL ", label)
	if ok:
		passed += 1
	else:
		failed += 1

func probe(id: String, mode: String, has_sites: bool) -> void:
	var town := ProbeTown.new()
	town.plan = {"streets":[{"from":[0,0],"to":[20,0],"half":2.0,"walk":2.0}]}
	town.streets = TownStreets.new(FlatRelief.new(),Vector3.ZERO,town.plan)
	if has_sites:
		# Only the existing branch discriminator, not a production worksite.
		town.industry.sites = {"fixture":[]}
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1,1,1)
	match mode:
		"valid":
			town.selected = {"selected":mesh}
		"null":
			town.selected = {"selected":null}
		"empty":
			town.selected = {"selected":ArrayMesh.new()}
		"first_null":
			town.selected = {"selected":null,"other":mesh}
		"missing":
			town.selected = {}
	var rows := [[5.0,0.0,33.0],[12.0,3.0,117.0]]
	root.add_child(town)
	town.props(id,rows)
	# Await actual physics-server synchronization before querying exact world.
	await physics_frame
	await physics_frame
	var expected := mode=="valid"
	var solid: Vector3 = Town.SOLID[id]
	var label := "%s %s sites=%s" % [id,mode,has_sites]
	var bodies := town.get_children()
	var ok := bodies.size()==(1 if expected else 0)
	if expected and bodies.size()==1:
		var body := bodies[0] as StaticBody3D
		ok = ok and body!=null and body.name==id.to_pascal_case()
		if body!=null:
			var views := body.find_children("*","MultiMeshInstance3D",true,false)
			var shapes := body.find_children("*","CollisionShape3D",true,false)
			ok = ok and views.size()==1 and shapes.size()==rows.size()
			if views.size()==1 and shapes.size()==rows.size():
				var view := views[0] as MultiMeshInstance3D
				ok = ok and view.visible and view.multimesh.mesh==mesh and view.multimesh.instance_count==rows.size()
				for i in rows.size():
					var row: Array = rows[i]
					var at := Transform3D(Basis(Vector3.UP,deg_to_rad(row[2])),Vector3(row[0],town.streets.height(row[0],row[1])+town.lift(row),row[1]))
					var hit := shapes[i] as CollisionShape3D
					# Dummy renderer returns identity even for translated instances.
					if DisplayServer.get_name()!="headless":
						ok = ok and view.multimesh.get_instance_transform(i).is_equal_approx(at)
					ok = ok and not hit.disabled and hit.shape is BoxShape3D and hit.shape.size.is_equal_approx(Vector3(solid.x*2,solid.y,solid.z*2))
					ok = ok and hit.transform.is_equal_approx(at.translated_local(Vector3.UP*solid.y*.5))
	# Exact real ray through each optional prop center; no unrelated colliders.
	for row in rows:
		var floor_y: float = town.streets.height(row[0],row[1])+town.lift(row)
		var from := Vector3(row[0],floor_y+solid.y+1,row[1])
		var to := Vector3(row[0],floor_y-.1,row[1])
		var ray := PhysicsRayQueryParameters3D.create(from,to)
		var found := town.get_world_3d().direct_space_state.intersect_ray(ray)
		ok = ok and (not found.is_empty())==expected
		if expected and not found.is_empty():
			ok = ok and found.collider==bodies[0]
	check(ok,label)
	town.free()
	await physics_frame

func run() -> void:
	if DisplayServer.get_name()=="headless":
		print("TOWNPROPS RENDER_BUFFER_NOT_WITNESSED (headless; physical transforms and actual ray checks remain strict)")
	for has_sites in [false,true]:
		for id in Town.SOLID:
			for mode in ["valid","null","empty","first_null","missing"]:
				await probe(id,mode,has_sites)
	print("TOWNPROPS RESULT passed=%d failed=%d" % [passed,failed])
	quit(0 if failed==0 and passed==80 else 1)
