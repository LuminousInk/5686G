extends "res://tests/south_roads.gd"

# Same seam, drape, face-for-face and Jolt checks as the southern lease.
# Only the expected deck on the three northern roads changes.
var covered := {"i35":0.,"nw":0.,"chalk":0.}
var saw_country := false


func binding(view: MeshInstance3D, id: String, radius: float) -> bool:
	if id not in covered:
		return super.binding(view,id,radius)
	var chunk := view.get_parent().get_parent()
	var index := int(world.chunks.find_key(chunk))
	if index<19 or index>27 or "--north" not in OS.get_cmdline_user_args():
		return super.binding(view,id,radius)
	var mat := view.material_override as ShaderMaterial
	if not mat or mat.shader!=preload("res://world/pavement.gdshader"):
		return problem(id,"expected existing pavement shader")
	var tex = mat.get_shader_parameter("road_deck")
	if not bound(tex) or tex.get_meta("asset_id","")!="8603000671":
		return problem(id,"missing real countryside deck in "+str(index))
	if tex.get_size()!=Vector2(2048,1280) or mat.get_shader_parameter("road_style")!=1:
		return problem(id,"incorrect road style")
	if not is_equal_approx(mat.get_shader_parameter("road_radius"),radius):
		return problem(id,"road width changed")
	var cut = mat.get_shader_parameter("road_south_z")
	if id=="i35" and not is_equal_approx(cut,world.position.z-13610.):
		return problem(id,"wrong limit at Dallas")
	var lane = world.get_node(NodePath(id))
	for i in lane.samples.size()-1:
		var a: Vector3 = lane.samples[i]
		var b: Vector3 = lane.samples[i+1]
		if floori(-a.z/world.plan.chunk)!=index:
			continue
		var segment := b.distance_to(a)
		if id=="i35":
			segment *= clampf((13610.+a.z)/maxf(.001,a.z-b.z),0.,1.)
		covered[id]+=segment
	saw_country = true
	return true


func town() -> bool:
	if not super.town():
		return false
	if "--north" in OS.get_cmdline_user_args():
		print("Country road metres including fades ",covered)
		if not saw_country or covered.i35<4200. or covered.nw<3100. or covered.chalk<2250.:
			return problem("north","incomplete northern coverage")
	elif saw_country:
		return problem("north","source-only build changed")
	return true
