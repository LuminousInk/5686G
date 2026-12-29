extends RefCounted
## Independent players for a shared, explicitly approved armed idle.

const Take = preload("res://tests/mutant_lab/take_player.gd")
const Source = preload("res://tests/mutant_lab/lineup_source.gd")
const Track = preload("res://tests/mutant_lab/guard_track.gd")
const Arsenal = preload("res://tests/mutant_lab/arsenal.gd")

var tracks: Array[Track] = []
var ready := false


static func valid(data: Variant) -> bool:
	return data is Dictionary and data.size() == 2 and Source._reference(data.get("take")) and \
			Source._reference(data.get("report"))


static func _period(proof: Dictionary, pin: String) -> int:
	if not proof.get("action") is String or proof.action != "idle" or not proof.get("result") is Dictionary:
		return 0
	for field in ["hold_sha256", "take_sha256", "source", "calibration", "raw_motion", "decoded_motion", "motion"]:
		if not Take._digest(proof.get(field)):
			return 0
	if not proof.get("graphical") is bool or not proof.graphical or proof.take_sha256 != pin:
		return 0
	if not proof.get("donor") is String or proof.donor != "ual2-standard":
		return 0
	if not proof.get("donor_action") is String or proof.donor_action != "Zombie_Idle_Loop":
		return 0
	var result: Dictionary = proof.result
	for key in ["loop", "display", "contact"]:
		if not result.get(key) is Dictionary:
			return 0
	if not Take._digest(result.display.get("plan")) or not Take._integer(result.display.get("bakes"), 10001):
		return 0
	if not result.get("bake_ticks") is Array or not result.display.bakes or result.display.bakes != result.bake_ticks.size():
		return 0
	if not Take._scalar(result.contact.get("hz")) or result.contact.hz != Track.RATE:
		return 0
	if not Take._scalar(result.get("relative_hand_error")) or result.relative_hand_error < 0 or result.relative_hand_error >= 0.0002:
		return 0
	for name in ["end_gap_mm", "seam_velocity_change_mm_s", "interior_peak_velocity_change_mm_s"]:
		if not Take._scalar(result.loop.get(name)) or result.loop[name] < 0:
			return 0
	if result.loop.end_gap_mm >= 0.01 or \
			result.loop.seam_velocity_change_mm_s > result.loop.interior_peak_velocity_change_mm_s + 0.5:
		return 0
	if not Take._integer(result.get("poses"), Track.RATE * 10 + 2):
		return 0
	if not Take._integer(result.contact.get("ticks"), Track.RATE * 10 + 2) or result.contact.ticks != result.poses:
		return 0
	var ticks := int(result.poses) - 1
	return ticks if ticks >= Track.RATE and ticks % (Track.RATE / 60) == 0 else 0


func mount(squad: Arsenal, plan: Dictionary) -> bool:
	if ready or not valid(plan) or not squad or squad.items.is_empty():
		return false
	var proof := Take.read(plan.report.path, plan.report.sha256)
	var ticks := _period(proof, plan.take.sha256)
	if ticks == 0:
		return false
	for i in squad.items.size():
		var item := squad.items[i]
		var track := Track.new()
		if proof.hold_sha256 != item.stance_pin or proof.source != item.wearer.actor.source_digest or \
				proof.calibration != item.stance.calibration or proof.result.display.plan != item.wearer.display.digest or \
				not track.attach(item, plan.take, ticks, i, squad.items.size()):
			close()
			return false
		tracks.append(track)
	ready = true
	return true


func restore(player: FPSController) -> bool:
	for track in tracks:
		var distance := player.global_position.distance_to(track.gear.wearer.body.global_position)
		if not track.cycle(0, 0.0, distance):
			return false
	return true


func close() -> void:
	for track in tracks:
		track.detach()
	tracks.clear()
	ready = false
