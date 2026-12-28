extends RefCounted
## Equipment follows two calibrated palm frames on the existing animated rig.
## The dominant hand drives the prop. Loss of support cancels the visible pose.

const Take = preload("res://tests/mutant_lab/take_player.gd")
const Join = preload("res://tests/mutant_lab/take_join.gd")
const Meter = preload("res://tests/mutant_lab/charge_meter.gd")
const Rotor = preload("res://tests/mutant_lab/prop_rotor.gd")
const Finish = preload("res://tests/mutant_lab/equipment_finish.gd")
const Source = preload("res://tests/mutant_lab/prop_source.gd")
const Wearer = preload("res://tests/mutant_lab/wearer.gd")
const Lineup = preload("res://tests/mutant_lab/lineup_source.gd")
const FORMAT := "mutant-lab-loadout-1"
const FIELDS := ["format", "source", "kit", "stance", "palms", "item", "support", "emitter"]
const PALM := ["bind", "point", "local", "wrist", "rotation"]
const MAX_DRIFT := 0.001
const MAX_TWIST := 0.003

var wearer: Wearer
var stance := Take.new()
var stance_pin := ""
var loadout_pin := ""
var reload_take: Take
var meter: Meter
var rotor: Rotor
var finish: Finish
var return_path := Join.new()
var carrier: Node3D
var item: Node3D
var support: Node3D
var emitter: Marker3D
var joints := PackedInt32Array()
var references: Array[Transform3D] = []
var grips := PackedVector3Array()
var positions := PackedVector3Array()
var drift := 0.0
var twist := 0.0
var ready := false
var rotations: Array[Quaternion] = []
var translations := PackedVector3Array()
var scales := PackedVector3Array()
var last_clock := -1.0
var last_distance := 0.0


static func _vector(row: Array) -> Vector3:
	return Vector3(row[0], row[1], row[2])


static func valid(data: Dictionary, actor: String, kit: String, count: int) -> bool:
	var fields := FIELDS.size() + int(data.has("reload")) + int(data.has("meter")) + int(data.has("spin"))
	if data.size() != fields or not data.has_all(FIELDS) or not data.format is String or data.format != FORMAT:
		return false
	if not Take._digest(data.source) or data.source != actor or not Take._digest(data.kit) or data.kit != kit:
		return false
	if not Lineup._reference(data.stance) or not Source.valid(data.item) or not Source.valid(data.support):
		return false
	if data.has("spin") and not Rotor.valid(data.spin, int(data.item.triangles)):
		return false
	if data.has("reload") and (not Lineup._reference(data.reload) or data.reload.sha256 == data.stance.sha256):
		return false
	if data.has("meter") and (not data.has("reload") or not Source.valid(data.meter) or \
			data.meter.sha256 in [data.item.sha256, data.support.sha256]):
		return false
	if not Take._vector(data.emitter, 3) or _vector(data.emitter).length() > 8.0 or \
			data.item.sha256 == data.support.sha256 or not data.palms is Array or data.palms.size() != 2:
		return false
	for palm in data.palms:
		if not palm is Dictionary or palm.size() != PALM.size() or not palm.has_all(PALM):
			return false
		if not Take._integer(palm.bind, count) or not Take._vector(palm.rotation, 4):
			return false
		for field in ["point", "local", "wrist"]:
			if not Take._vector(palm[field], 3) or _vector(palm[field]).length() > 8.0:
				return false
		var q: Array = palm.rotation
		var rotation := Quaternion(q[0], q[1], q[2], q[3])
		if absf(rotation.length_squared() - 1.0) > 0.0001:
			return false
		var point := rotation.normalized() * _vector(palm.local) + _vector(palm.wrist)
		if point.distance_to(_vector(palm.point)) > MAX_DRIFT:
			return false
	return data.palms[0].bind != data.palms[1].bind and \
			_vector(data.palms[0].point).distance_to(_vector(data.palms[1].point)) > 0.001


func _setup(data: Dictionary, stock: Source) -> bool:
	var pose: Dictionary = data.stance
	if not stance.prepare(wearer.visual, wearer.actor, pose.path, pose.sha256) or stance.action != &"hold":
		return false
	var original := wearer.fit.pair.idle
	stance_pin = pose.sha256
	if stance.calibration != original.calibration or stance.reference != original.reference or stance.tick != original.tick:
		return false
	if data.has("reload"):
		reload_take = Take.new()
		var refill: Dictionary = data.reload
		if not reload_take.prepare(wearer.visual, wearer.actor, refill.path, refill.sha256) or \
				reload_take.action != &"reload" or not Join.matches(stance, reload_take):
			return false
	for row in data.palms:
		var joint := stance.skin.get_bind_bone(int(row.bind))
		if joint < 0 or joint >= stance.rig.get_bone_count() or joint in joints:
			return false
		joints.append(joint)
		var q: Array = row.rotation
		var rotation := Quaternion(q[0], q[1], q[2], q[3]).normalized()
		references.append(Transform3D(Basis(rotation), _vector(row.wrist)))
		grips.append(_vector(row.local))
		positions.append(_vector(row.point))
	carrier = Node3D.new()
	carrier.name = "HeldEquipment"
	carrier.hide()
	item = stock.instance(data.item)
	if not item:
		return false
	carrier.add_child(item)
	if data.has("spin"):
		rotor = Rotor.new()
		if not rotor.mount(item, data.spin, stock.rotor_meshes, _vector(data.emitter)):
			return false
		item = rotor.display
	support = stock.instance(data.support)
	if not support:
		return false
	carrier.add_child(support)
	if data.has("meter"):
		meter = Meter.new()
		if not meter.attach(carrier, stock, data.meter):
			return false
	emitter = Marker3D.new()
	emitter.position = _vector(data.emitter)
	carrier.add_child(emitter)
	wearer.visual.add_child(carrier)
	if not stance.mount(wearer.visual):
		return false
	for i in stance.rig.get_bone_count():
		rotations.append(stance.rig.get_bone_pose_rotation(i))
		translations.append(stance.rig.get_bone_pose_position(i))
		scales.append(stance.rig.get_bone_pose_scale(i))
	if reload_take:
		if not reload_take.mount(wearer.visual):
			return false
		reload_take.begin()
		var steps := roundi(reload_take.animation.length * Take.RATE)
		for i in steps + 1:
			reload_take.seek(i / float(Take.RATE))
			if not _align():
				return false
			return_path.add(carrier.transform * emitter.position)
	stance.begin()
	if not _align():
		return false
	return carrier.position.length() <= MAX_DRIFT and \
			carrier.quaternion.angle_to(Quaternion.IDENTITY) <= MAX_TWIST


func attach(actor: Wearer, path: String, pin: String, stock: Source = null) -> bool:
	if wearer or not actor or actor.holding or not actor._showing_detail() or not actor.fit.ready or not actor.fit.dressed:
		return false
	var data := Take.read(path, pin)
	if not valid(data, actor.actor.source_digest, actor.fit.settings_pin, actor.actor.binds):
		return false
	wearer = actor
	if not _setup(data, stock if stock else Source.new()):
		detach()
		return false
	ready = true
	wearer.holding = true
	loadout_pin = pin
	carrier.show()
	return true


func _align() -> bool:
	var visual := wearer.visual.global_transform.affine_inverse() * stance.rig.global_transform
	var first := (visual * stance.rig.get_bone_global_pose(joints[0])).orthonormalized()
	var second := (visual * stance.rig.get_bone_global_pose(joints[1])).orthonormalized()
	var change := first * references[0].inverse()
	var expected := change * references[1]
	drift = (change * positions[1]).distance_to(second * grips[1])
	twist = second.basis.get_rotation_quaternion().angle_to(expected.basis.get_rotation_quaternion())
	if not change.is_finite() or not is_finite(drift) or not is_finite(twist) or drift > MAX_DRIFT or twist > MAX_TWIST:
		return false
	carrier.transform = change
	return true


func intact() -> bool:
	return ready and wearer and wearer.holding and wearer._showing_detail() and wearer.fit.ready and \
			wearer.fit.dressed and is_instance_valid(stance.player) and is_instance_valid(stance.rig) and \
			(not reload_take or is_instance_valid(reload_take.player)) and \
			is_instance_valid(carrier) and carrier.get_parent() == wearer.visual and \
			(not meter or (is_instance_valid(meter.root) and meter.root.get_parent() == carrier and meter.intact())) and \
			(not rotor or (rotor.display == item and rotor.intact())) and \
			(not finish or finish.intact()) and \
			is_instance_valid(emitter) and emitter.get_parent() == carrier and emitter.visible and \
			is_instance_valid(item) and item.get_parent() == carrier and item.visible and \
			is_instance_valid(support) and support.get_parent() == carrier and support.visible


func sample(seconds: float, clock: float, distance: float) -> bool:
	return _sample(stance, seconds, clock, distance)


func refill(phase: float, clock: float, distance: float) -> bool:
	if not reload_take:
		return false
	return _sample(reload_take, phase * reload_take.animation.length, clock, distance)


func _sample(motion: Take, seconds: float, clock: float, distance: float) -> bool:
	if not ready or not is_instance_valid(carrier):
		return false
	if not intact() or not is_finite(seconds) or seconds < 0.0 or seconds > motion.animation.length:
		carrier.hide()
		return false
	# The take includes costume clearance. Reapplying the original adjustment
	# would rotate the shoulders twice and separate the hands.
	motion.seek(seconds)
	if not _align():
		carrier.hide()
		return false
	return _heat(clock, distance)


func _heat(clock: float, distance: float) -> bool:
	carrier.visible = wearer.heat.sample(clock, distance)
	if carrier.visible:
		last_clock = clock
		last_distance = distance
	return carrier.visible


func detach() -> void:
	ready = false
	if finish:
		finish.detach()
		finish = null
	if reload_take and is_instance_valid(reload_take.player):
		reload_take.player.free()
	reload_take = null
	return_path = Join.new()
	meter = null
	rotor = null
	if is_instance_valid(carrier):
		carrier.free()
	if is_instance_valid(stance.player):
		stance.player.free()
	if wearer:
		wearer.holding = false
		if wearer.active and is_instance_valid(stance.rig) and rotations.size() == stance.rig.get_bone_count():
			for i in rotations.size():
				stance.rig.set_bone_pose_rotation(i, rotations[i])
				stance.rig.set_bone_pose_position(i, translations[i])
				stance.rig.set_bone_pose_scale(i, scales[i])
			stance.rig.force_update_all_bone_transforms()
			# A script launched as a main scene can receive PREDELETE after
			# leaving the tree. No global heat transforms exist at that point.
			if last_clock >= 0.0 and stance.rig.is_inside_tree():
				wearer.heat.sample(last_clock, last_distance)
	last_clock = -1.0
	rotations.clear()
	translations.clear()
	scales.clear()
	wearer = null
	stance = Take.new()
	stance_pin = ""
	loadout_pin = ""
	carrier = null
	item = null
	support = null
	emitter = null
	grips.clear()
	positions.clear()
	references.clear()
	joints.clear()
