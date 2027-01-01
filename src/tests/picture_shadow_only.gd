extends SceneTree
# Synthetic geometry; real native Picture.lighten and YardShade. No raw asset
# dependency or headless pixel claim.
class FixtureZone extends Node3D:
	var lighting := {"sun":DirectionalLight3D.new(),"lamp":OmniLight3D.new()}

var failures := 0
var passed := 0


func _initialize() -> void:
	run.call_deferred()


func gate(ok: bool, label: String) -> void:
	print("PICTURE_SHADOW_", "PASS " if ok else "FAIL ",label)
	if ok:
		passed += 1
	else:
		failures += 1


func mesh_node(parent: Node3D, title: String, x: float, mode: GeometryInstance3D.ShadowCastingSetting) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = title
	mesh.mesh = BoxMesh.new()
	mesh.position.x = x
	mesh.cast_shadow = mode
	parent.add_child(mesh)
	return mesh


func stock(parent: Node3D, title: String, x: float) -> Dictionary:
	var model := Node3D.new()
	model.name = title
	model.position.x = x
	parent.add_child(model)
	var visible_model := mesh_node(model,"AuthoredVisualFixture",0.,GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	YardShade.simplify(model,"railcar/railcar_blue")
	var proxy := model.get_node_or_null("Shade") as MeshInstance3D
	return {"root":model,"visible_model":visible_model,"proxy":proxy}


func run() -> void:
	var zone := FixtureZone.new()
	root.add_child(zone)
	zone.add_child(zone.lighting.sun)
	zone.add_child(zone.lighting.lamp)
	var game := Node3D.new()
	game.name = "Game"
	zone.add_child(game)
	var yard := Node3D.new()
	yard.name = "YardSet"
	game.add_child(yard)
	var far := stock(yard,"FarRailcar",34.6)
	var near := stock(yard,"NearRailcar",30.0)
	var boundary := stock(yard,"AtThreshold",34.0)
	var outside := stock(zone,"OutsideYard",83.0)
	var sage := mesh_node(zone,"Sage",1.,GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	var grass := mesh_node(zone,"Bunchgrass",1.,GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	var distant_visible := mesh_node(yard,"DistantOrdinary",60.,GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	var near_visible := mesh_node(yard,"NearOrdinary",12.,GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	var distant_hidden := mesh_node(yard,"AlreadyHidden",58.,GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	distant_hidden.hide()
	for row in [far,near,boundary,outside]:
		gate(row.proxy!=null and row.proxy.visible and row.proxy.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and row.visible_model.visible and row.visible_model.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"actual YardShade native proxy origin "+String(row.root.name))
		if row.proxy==null:
			zone.free()
			quit(2)
			return
	var far_id: int = far.proxy.mesh.get_instance_id()
	var near_id: int = near.proxy.mesh.get_instance_id()
	var stock_id: int = far.visible_model.mesh.get_instance_id()
	for level in [0,1,2,0]:
		Picture.lighten(game,root,level)
		gate(not far.proxy.visible and not far.proxy.is_visible_in_tree() and far.proxy.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and far.proxy.mesh.get_instance_id()==far_id,"distant shadow-only proxy hidden, never converted to visible white geometry level "+str(level))
		gate(far.visible_model.visible and far.visible_model.is_visible_in_tree() and far.visible_model.mesh.get_instance_id()==stock_id and far.visible_model.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"genuine visible art retained level "+str(level))
		gate(near.proxy.visible and near.proxy.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and near.proxy.mesh.get_instance_id()==near_id and boundary.proxy.visible and boundary.proxy.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,"near and exactly 34 m proxies unaffected level "+str(level))
		gate(outside.proxy.visible and outside.proxy.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,"outside YardSet shadow-only unaffected level "+str(level))
		gate(not sage.visible and sage.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and grass.visible and grass.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"named decor shadow-only safe, ordinary decor unchanged level "+str(level))
		gate(distant_visible.visible and distant_visible.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and near_visible.visible and near_visible.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON and not distant_hidden.visible and distant_hidden.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"ordinary visible and hidden geometry keep intended mode level "+str(level))
		gate(is_equal_approx(root.mesh_lod_threshold,[6.0,3.0,1.5][level]) and zone.lighting.sun.directional_shadow_mode==(DirectionalLight3D.SHADOW_ORTHOGONAL if level<2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS) and is_equal_approx(zone.lighting.sun.directional_shadow_max_distance,[24.0,34.0,48.0][level]) and is_equal_approx(zone.lighting.sun.directional_shadow_split_1,.32) and not zone.lighting.lamp.shadow_enabled,"original quality budget exactly unchanged level "+str(level))
	print("PICTURE_SHADOW_RESULT passed=",passed," failed=",failures)
	zone.free()
	YardShade.shapes.clear()
	quit(0 if failures==0 else 2)
