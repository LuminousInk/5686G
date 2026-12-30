class_name OwnerFleetFit
extends RefCounted

const Assets = preload("owner_fleet_assets.gd")

# New compatibility contract, not recovered old fleet controller.
# It is intentionally not called from current game in R001. Owner review must
# provide measured model alignment, wheel radius/side axis, axle shares and
# actual body/door/camera fit after measuring the selected original asset.
# No inferred original vehicle handling and no changes to public truck tuning.


static func finite3(row) -> bool:
	if not Assets.vector_row(row):
		return false
	for v in row:
		if not Assets.number(v,-40,40):
			return false
	return true


static func vec(row: Array) -> Vector3:
	return Assets.vector(row)


static func normalized(v: Vector3) -> bool:
	return v.is_finite() and absf(v.length()-1.0)<.002


static func transform(row) -> Transform3D:
	if not row is Array or row.size()!=4:
		return Transform3D(Basis.IDENTITY,Vector3.INF)
	for v in row:
		if not Assets.vector_row(v):
			return Transform3D(Basis.IDENTITY,Vector3.INF)
	var x := vec(row[0])
	var y := vec(row[1])
	var z := vec(row[2])
	var p := vec(row[3])
	var b := Basis(x,y,z)
	# Explicit uniform positive scale is allowed only as reviewed owner fit,
	# preserving source shape. No inferred scale, shear, reflection or
	# nonuniform distortion.
	var scale := x.length()
	if not Assets.number(scale,.005,10) or absf(y.length()-scale)>.0001 or absf(z.length()-scale)>.0001:
		return Transform3D(Basis.IDENTITY,Vector3.INF)
	var rot := Basis(x/scale,y/scale,z/scale)
	if not rot.is_equal_approx(rot.orthonormalized()) or rot.determinant()<.999:
		return Transform3D(Basis.IDENTITY,Vector3.INF)
	return Transform3D(b,p)


static func validate(art: Dictionary, profile, chassis_only: bool=false) -> Dictionary:
	var keys: Array=["schema","asset_sha256","model_to_chassis","wheels","boxes","mass","center","inertia"]
	if not chassis_only:
		keys.append_array(["seat","door_exits","camera","anchors"])
	if art.is_empty() or not profile is Dictionary or not Assets.exact_keys(profile,keys):
		return {}
	if not Assets.integer(profile.schema,1,1) or profile.asset_sha256!=art.original_sha256:
		return {}
	var align := transform(profile.model_to_chassis)
	if not align.origin.is_finite():
		return {}
	var rows = profile.wheels
	if not rows is Array or rows.size()!=art.bindings.size() or not (rows.size() in Assets.WHEEL_COUNTS):
		return {}
	var by_index := {}
	for binding in art.bindings:
		by_index[binding.gltf_index]=binding
	var weights := Vector3.ZERO
	var front_count := 0
	var valid: Array[Dictionary] = []
	var seen := {}
	for row in rows:
		if not row is Dictionary or not Assets.exact_keys(row,["node","hub","radius","steer","drive_share","brake_share","load_share","pair"]):
			return {}
		if not Assets.integer(row.node,0,4095) or not by_index.has(int(row.node)) or seen.has(int(row.node)):
			return {}
		if not finite3(row.hub) or not Assets.number(row.radius,.15,1.8):
			return {}
		if not row.steer is bool or not Assets.number(row.drive_share,0,1) or not Assets.number(row.brake_share,0,1) or not Assets.number(row.load_share,.001,1):
			return {}
		if not Assets.integer(row.pair,-1,4095) or int(row.pair)==int(row.node):
			return {}
		var binding: Dictionary = by_index[int(row.node)]
		var hub := vec(row.hub)
		var original_rest: Transform3D = align*binding.rest
		if original_rest.origin.distance_to(hub)>.025:
			return {}
		var axis: Vector3 = (original_rest.basis*binding.spin_axis).normalized()
		if not normalized(axis) or absf(axis.dot(Vector3.RIGHT))<.95:
			return {}
		# All wheel tread bottoms should agree with the measured source
		# ground plane; deviations need deliberate fit review, not a hidden fix.
		if absf(hub.y-float(row.radius))>.12:
			return {}
		seen[int(row.node)]=valid.size()
		front_count+=int(row.steer)
		weights+=Vector3(float(row.drive_share),float(row.brake_share),float(row.load_share))
		valid.append({"node":int(row.node),"hub":hub,"radius":float(row.radius),"steer":row.steer,
			"drive_share":float(row.drive_share),"brake_share":float(row.brake_share),"load_share":float(row.load_share),
			"pair_node":int(row.pair),"pair_index":-1,"art":binding.node,"rest":original_rest,"wheel_axis":axis})
	if front_count<=0 or weights.distance_to(Vector3.ONE)>.0001:
		return {}
	for i in range(valid.size()):
		var row: Dictionary=valid[i]
		if row.pair_node==-1:
			# Single-track motorcycle: no fabricated mirrored wheel.
			if valid.size()!=2 or absf(row.hub.x)>.08:
				return {}
			continue
		if not seen.has(row.pair_node):
			return {}
		var j: int=seen[row.pair_node]
		var other: Dictionary=valid[j]
		if other.pair_node!=row.node or row.hub.x*other.hub.x>=0 or absf(row.hub.z-other.hub.z)>.12:
			return {}
		row.pair_index=j
		valid[i]=row
	if not Assets.number(profile.mass,50,30000) or not finite3(profile.center):
		return {}
	# Inertia is newly reviewed game tuning, not raw art. Different bounds
	# from geometry vectors because unit-mass moments are much larger.
	if not profile.inertia is Array or profile.inertia.size()!=3:
		return {}
	for v in profile.inertia:
		if not Assets.number(v,1,1000000):
			return {}
	if not profile.boxes is Array or profile.boxes.is_empty() or profile.boxes.size()>24:
		return {}
	var boxes: Array[Dictionary]=[]
	var full: AABB=align*art.bounds
	for box in profile.boxes:
		if not box is Dictionary or not Assets.exact_keys(box,["at","size"]) or not finite3(box.at) or not finite3(box.size):
			return {}
		var at:=vec(box.at)
		var size:=vec(box.size)
		if minf(size.x,minf(size.y,size.z))<.08 or not full.grow(.1).encloses(AABB(at-size*.5,size)):
			return {}
		boxes.append({"at":box.at.duplicate(),"size":box.size.duplicate()})
	if chassis_only:
		# Isolated chassis evidence only: no guessed seat, door or camera.
		# Never pass this incomplete fit to a real player vehicle selector.
		return {"id":art.id,"model":art.model,"alignment":align,"wheels":valid,
			"body":{"mass":float(profile.mass),"center":profile.center.duplicate(),"inertia":profile.inertia.duplicate(),"boxes":boxes},
			"bounds":full,"scope":"chassis_only"}
	if not finite3(profile.seat) or not full.grow(.2).has_point(vec(profile.seat)):
		return {}
	if not profile.door_exits is Array or profile.door_exits.is_empty() or profile.door_exits.size()>12 or not profile.camera is Dictionary or not Assets.exact_keys(profile.camera,["hood","chase_height","chase_distance"]):
		return {}
	for exit in profile.door_exits:
		if not finite3(exit):
			return {}
		var spot:=vec(exit)
		# Exit must be outside the measured footprint in horizontal plane;
		# actual geometry ray, ground normal and capsule are later live gates.
		if spot.x>=full.position.x and spot.x<=full.end.x and spot.z>=full.position.z and spot.z<=full.end.z:
			return {}
	if (profile.camera.hood!=null and not finite3(profile.camera.hood)) or not Assets.number(profile.camera.chase_height,.5,12) or not Assets.number(profile.camera.chase_distance,2,24):
		return {}
	# Existing fictional presentation markers only, all separately owner
	# reviewed against measured source art. No inferred attachment points.
	if not profile.anchors is Dictionary or not Assets.exact_keys(profile.anchors,["HoodMount","BumperMount","Exhaust","HeadlampL","HeadlampR","TailL","TailR","RoofGun","GunPitch","Armor"]):
		return {}
	for id in profile.anchors:
		# Unknown decorative lights/exhaust stay explicitly unavailable.
		# Existing current generic display/socket positions still require
		# actual newly reviewed surface anchors, never hidden guesses.
		if profile.anchors[id]==null and id in ["Exhaust","HeadlampL","HeadlampR","TailL","TailR"]:
			continue
		if not finite3(profile.anchors[id]) or not full.grow(.35).has_point(vec(profile.anchors[id])):
			return {}
	if profile.camera.hood!=null and not full.grow(.35).has_point(vec(profile.camera.hood)):
		return {}
	# The actual native receipt, not this arithmetic, gates activation.
	return {"id":art.id,"model":art.model,"alignment":align,"wheels":valid,
		"body":{"mass":float(profile.mass),"center":profile.center.duplicate(),"inertia":profile.inertia.duplicate(),"boxes":boxes},
		"seat":vec(profile.seat),"door_exits":profile.door_exits.duplicate(true),"camera":profile.camera.duplicate(true),"anchors":profile.anchors.duplicate(true),"bounds":full,"scope":"full"}
