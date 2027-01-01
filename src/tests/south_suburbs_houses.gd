extends RefCounted

const Provider = preload("res://world/south/suburbs/provider.gd")
const Houses = Provider.Houses
const Blocks = Provider.Blocks


static func sources(world,owner: bool,check: Callable) -> void:
	var refs: Dictionary = world.resolver.references
	check.call(Houses.matches_catalog(refs),"original standalone reference identities")
	var changed := refs.duplicate(true)
	changed[Blocks.EMPTY] = refs["LS-DEB49093C9"]
	check.call(not Houses.matches_catalog(changed),"whole Sanctuary package accepted")
	changed[Blocks.EMPTY] = refs["LS-FAE6C4C2BA"]
	check.call(not Houses.matches_catalog(changed),"unqualified destroyed collection accepted")
	changed[Blocks.EMPTY] = refs[Blocks.EMPTY]
	changed[Blocks.CABIN] = refs["LS-5F2A12410E"]
	check.call(not Houses.matches_catalog(changed),"unqualified shop accepted")
	for tag in Houses.REFERENCES:
		check.call(Houses.prepare(tag,refs[tag]).is_empty(),"catalog alone counted as imported "+tag)
	var cm := Transform3D(Basis.from_scale(Vector3.ONE*.01),Vector3.ZERO)
	check.call(Houses.usable(cm),"centimetre-scale architectural part rejected")
	cm.basis.y = cm.basis.x
	check.call(not Houses.usable(cm),"singular basis accepted")
	for tag in Houses.PATHS:
		check.call(not Provider.Native.authentic(tag,Houses.PATHS[tag],tag.to_utf8_buffer()),"unverified GLB accepted "+tag)
	check.call(Provider.Native.read("LS-FAE6C4C2BA").is_empty(),"destroyed collection lookup")
	var reject := func(): return false
	var read_forbidden := func(_tag):
		check.call(false,"unreviewed assembly read")
		return {}
	check.call(Houses.qualify(refs,reject,read_forbidden).is_empty(),"unreviewed architecture accepted")
	if owner:
		check.call(world.sectors.has_meta(Provider.BOUND),"HOLD owner-selected native structural meshes unavailable")
	else:
		check.call(not world.sectors.has_meta(Provider.BOUND),"source-only activation")
		if not Provider.Native.ready():
			check.call(not Provider.install(world),"incomplete files installed")
			check.call(not Provider.install(world,Callable(),read_forbidden),"unreviewed reader accepted")


static func live_shapes(group: Marker3D,plots: Array,check: Callable) -> Array[RID]:
	var skip: Array[RID] = []
	if not group:
		check.call(false,"HOLD missing original house group")
		return skip
	check.call(group.get_child_count()==Houses.REFERENCES.size(),"one body per selected variant")
	var cover := {}
	for tag: String in Houses.REFERENCES:
		var body := group.get_node_or_null(tag) as StaticBody3D
		if not body or body.get_meta("provider_id","")!=Houses.REFERENCES[tag]:
			check.call(false,"wrong original "+tag)
			continue
		check.call(body.get_meta("resolved_path","")==Houses.PATHS[tag] and
			body.get_meta("source_sha256","")==Houses.DIGESTS[tag],"wrong derived bytes "+tag)
		check.call(body.get_meta("source_nodes",[]).size()==Houses.FITS[tag][2],"architecture census "+tag)
		skip.append(body.get_rid())
		cover[tag] = body.get_meta("upper_cover",-1.)
		var count := 0
		for plot in plots:
			if plot.tag!=tag:
				continue
			var hit := body.get_child(count) as CollisionShape3D if count<body.get_child_count() else null
			check.call(hit and hit.shape is ConcavePolygonShape3D and not hit.disabled and
				hit.shape.get_faces().size()==3*Houses.FITS[tag][1] and
				hit.global_transform.is_equal_approx(plot.pose),"actual structural collision "+tag)
			count += 1
		var views := body.find_children("*","MultiMeshInstance3D",false,false)
		check.call(body.get_shape_owners().size()==count and not views.is_empty(),"missing original batches "+tag)
		if tag==Blocks.EMPTY:
			check.call(views.size()==1,"shell parts individually published")
		var vertices := 0
		for view in views:
			var batch: MultiMesh = view.multimesh
			if not view.is_visible_in_tree() or not batch or not batch.mesh is ArrayMesh or count==0:
				check.call(false,"missing visible mesh "+tag)
				continue
			check.call(batch.instance_count%count==0 and batch.instance_count>0,"mesh batch "+tag)
			vertices += batch.mesh.get_faces().size()*batch.instance_count
		check.call(vertices==count*3*Houses.FITS[tag][1],"triangle census "+tag)
	check.call(cover.get(Blocks.EMPTY,-1.)>=0. and cover.get(Blocks.EMPTY,1.)<cover.get(Blocks.CABIN,0.),"upper surface loss")
	return skip
