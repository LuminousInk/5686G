extends SceneTree

const Resolver = preload("res://world/asset_tag_resolver.gd")
const Fit = preload("res://world/recovered_cc0.gd")
const Content = preload("res://content_path.gd")
const TARGETS := ["boneyard_generator_06","boneyard_cutout_dynamo","boneyard_freight_crate_07",
	"boneyard_welded_gate_08","boneyard_cutout_screen","boneyard_cutout_set"]
const TOW := ["boneyard_tow_desk","boneyard_tow_spare"]
var checks := 0
var fails := 0
var mounted := 0
var preserved := 0


func _initialize() -> void:
	run.call_deferred()


func ck(test: bool, label: String) -> void:
	checks += 1
	if not test:
		fails += 1
		printerr("CC0_FAIL ",label)
	else:
		print("CC0_PASS ",label)


func read(relative: String) -> Dictionary:
	var data = JSON.parse_string(FileAccess.get_file_as_string(Content.file(relative)))
	return data if data is Dictionary else {}


func hit(body: Node) -> CollisionShape3D:
	for node in body.get_children():
		if node is CollisionShape3D:
			return node
	return null


func equal_collision(before: Node3D, after: Node3D) -> bool:
	var a_body := before as StaticBody3D
	var b_body := after as StaticBody3D
	var a := hit(before)
	var b := hit(after)
	if not a_body or not b_body or not a or not b or not a.shape is BoxShape3D or not b.shape is BoxShape3D:
		return false
	var x := a.shape as BoxShape3D
	var y := b.shape as BoxShape3D
	return x.size.is_equal_approx(y.size) and a.transform.is_equal_approx(b.transform) and before.transform.is_equal_approx(after.transform) and a_body.collision_layer==b_body.collision_layer and a_body.collision_mask==b_body.collision_mask


func run() -> void:
	var manifest := read("assets/archive_manifest.json")
	var zone := read("zones/boneyard.json")
	ck(not manifest.is_empty() and not zone.is_empty(),"read exact authored manifest/zone")
	if manifest.is_empty() or zone.is_empty():
		quit(1)
		return
	var rows := {}
	for row in zone.objects:
		rows[row.instance_id] = row
	OS.set_environment(Fit.SWITCH,"0")
	var baseline = Resolver.new(manifest)
	OS.set_environment(Fit.SWITCH,"1")
	var review = Resolver.new(manifest)
	var targets := TARGETS.duplicate()
	for id in TOW:
		if rows.has(id):
			targets.append(id)
		elif OS.get_environment("LONESTAR_RECOVERED_CC0_REQUIRE_TOW")=="1":
			ck(false,id+" required exact Last Tow row absent")
		else:
			print("CC0_HOLD ",id," Last Tow exact source rows not active")
	for id: String in targets:
		ck(rows.has(id),id+" exists in actual zone data")
		if not rows.has(id):
			continue
		var row: Dictionary = rows[id]
		var expected: Dictionary = Fit.SLOTS[id]
		ck(row.archive_key==expected.slot,id+" exact historical role")
		ck(baseline.recovered.path_for(row).is_empty(),id+" default review off")
		var old_path: String = baseline.lookup(row)
		var path: String = review.lookup(row)
		var prior: Node3D = baseline.create(row)
		var actual: Node3D = review.create(row)
		root.add_child(prior)
		root.add_child(actual)
		await process_frame
		ck(equal_collision(prior,actual),id+" exact existing collider and body transform")
		var clone := row.duplicate(true)
		clone.instance_id = "cc0_review_unlisted_instance"
		ck(baseline.lookup(clone)==review.lookup(clone),id+" no global same-role replacement")
		var wrong := row.duplicate(true)
		wrong.archive_key = "unrelated/role"
		ck(review.recovered.path_for(wrong).is_empty(),id+" role guard")
		if not old_path.is_empty():
			ck(path==old_path and actual.get_meta("resolved_path","")==prior.get_meta("resolved_path",""),id+" original mounted source wins")
			preserved += 1
		else:
			ck(path==expected.path,id+" exact original CC0 source chosen with raw hash")
			var ok: bool = actual.get_meta("resolved_path","")==expected.path and actual.has_meta("recovered_cc0_fit")
			ck(ok,id+" native imported visual fitted, no fallback")
			if ok:
				var fit: Dictionary = actual.get_meta("recovered_cc0_fit")
				var target_size := Vector3(row.fallback_greybox.size[0],row.fallback_greybox.size[1],row.fallback_greybox.size[2])
				var fitted: Vector3 = fit.fitted_size
				var coverage: Vector3 = fit.coverage
				ck(fitted.x<=target_size.x+Fit.MAX_OVERHANG and fitted.y<=target_size.y+Fit.MAX_OVERHANG and fitted.z<=target_size.z+Fit.MAX_OVERHANG and coverage[coverage.min_axis_index()]>=Fit.MIN_COVERAGE,id+" strict measured envelope")
				ck(absf(fit.minimum_y)<=Fit.MAX_OVERHANG and fit.textured_surfaces>0 and fit.texture_max<=Fit.MAX_TEX,id+" grounded original material geometry")
				ck(actual.get_meta("resolved_source","")==expected.source and actual.get_meta("resolved_tier","")=="C",id+" native exact source metadata")
				print("CC0_NATIVE_FIT ",id," actual ",fit)
				mounted += 1
		prior.free()
		actual.free()
	ck(mounted+preserved==targets.size(),"every selected instance fitted or genuine preexisting source preserved")
	print("CC0_SCOPED_NATIVE_RESULT ",checks-fails,"/",checks," mounted=",mounted," preserved=",preserved," no terrain/route/physical device claim")
	quit(1 if fails else 0)
