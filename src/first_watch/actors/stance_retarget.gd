extends RefCounted

# Optional local animation-library bake only. Map the existing authored
# local rotation relative to the donor rest onto the target's own rest.
# No authored key timing, target rest, length or scale is replaced.
static func rest_relative(value: Quaternion, from: Basis, to: Basis) -> Quaternion:
	var donor := from.orthonormalized().get_rotation_quaternion()
	var target := to.orthonormalized().get_rotation_quaternion()
	return (target*donor.inverse()*value).normalized()


static func retarget(source: Animation, donor: Skeleton3D, target: Skeleton3D) -> Animation:
	if not source or target.find_bone("pelvis")<0 or donor.find_bone("pelvis")<0:
		return null
	var mapped := source.duplicate() as Animation
	var home := target.get_bone_rest(target.find_bone("pelvis")).origin
	var rest := donor.get_bone_rest(donor.find_bone("pelvis")).origin
	if is_zero_approx(rest.z) or is_zero_approx(home.z):
		return null
	for i in range(mapped.get_track_count()-1,-1,-1):
		var path := mapped.track_get_path(i)
		if path.get_subname_count()!=1:
			return null
		var bone := path.get_subname(0)
		var from := donor.find_bone(bone)
		var to := target.find_bone(bone)
		if from<0 or to<0:
			return null
		var a := donor.get_bone_parent(from)
		var b := target.get_bone_parent(to)
		if (a<0)!=(b<0) or (a>=0 and donor.get_bone_name(a)!=target.get_bone_name(b)):
			return null
		if mapped.track_get_type(i)==Animation.TYPE_POSITION_3D and bone=="pelvis":
			for key in mapped.track_get_key_count(i):
				var pos: Vector3 = mapped.track_get_key_value(i,key)
				mapped.track_set_key_value(i,key,home+(pos-rest)*(home.z/rest.z))
		elif mapped.track_get_type(i)==Animation.TYPE_ROTATION_3D:
			var donor_basis := donor.get_bone_rest(from).basis
			var target_basis := target.get_bone_rest(to).basis
			if not donor_basis.is_finite() or not target_basis.is_finite() or is_zero_approx(donor_basis.determinant()) or is_zero_approx(target_basis.determinant()):
				return null
			for key in mapped.track_get_key_count(i):
				var rotation: Quaternion = mapped.track_get_key_value(i,key)
				if not rotation.is_finite() or is_zero_approx(rotation.length_squared()):
					return null
				mapped.track_set_key_value(i,key,rest_relative(rotation,donor_basis,target_basis))
		else:
			mapped.remove_track(i)
			continue
		mapped.track_set_path(i,NodePath("Rig/Skeleton3D:"+String(bone)))
	mapped.loop_mode = Animation.LOOP_LINEAR
	return mapped
