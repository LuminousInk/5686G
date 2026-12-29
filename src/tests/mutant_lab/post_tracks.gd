extends RefCounted
## Offsets, breath and reactions belong to one pin. All three motions must
## meet the equipped pose on the full skeleton in the native player.

const Held = preload("res://tests/mutant_lab/held.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const Track = preload("res://tests/mutant_lab/guard_track.gd")
const Set = preload("res://tests/mutant_lab/guard_set.gd")
const Reaction = preload("res://tests/mutant_lab/armed_reaction.gd")
const FIELDS := ["stance", "idle", "flinch", "stagger"]

var idle := Track.new()
var impact := Reaction.new()
var muzzle := Transform3D.IDENTITY
var offset := 0
var returning := false
var total := 0
var elapsed := 0
var demand := 0
var engaged := false


static func valid(sheet: Variant) -> bool:
	if not sheet is Dictionary or sheet.size() != FIELDS.size() or not sheet.has_all(FIELDS):
		return false
	if not Take._digest(sheet.stance):
		return false
	var pins := [sheet.stance]
	for key in ["idle", "flinch", "stagger"]:
		if not Set.valid(sheet[key]):
			return false
		for part in ["take", "report"]:
			var pin: String = sheet[key][part].sha256
			if pin in pins:
				return false
			pins.append(pin)
	return true


static func _planted(contact: Dictionary, count: int) -> bool:
	if not Take._scalar(contact.get("hz")) or contact.hz != Track.RATE:
		return false
	if not Take._scalar(contact.get("ticks")) or contact.ticks != count:
		return false
	for key in ["cross_region_ticks", "new_deforming_pair_ticks", "new_rigid_pair_ticks", "new_same_region_ticks"]:
		if not Take._integer(contact.get(key), count + 1):
			return false
	if contact.cross_region_ticks or contact.new_deforming_pair_ticks or \
			contact.new_same_region_ticks != contact.new_rigid_pair_ticks:
		return false
	var feet = contact.get("feet")
	if not feet is Dictionary or not feet.has_all(["l", "r"]):
		return false
	for side in ["l", "r"]:
		var foot = feet[side]
		if not foot is Dictionary or not Take._scalar(foot.get("peak_stance_excursion_mm")):
			return false
		if foot.peak_stance_excursion_mm < 0 or foot.peak_stance_excursion_mm >= 1:
			return false
		if not Take._scalar(foot.get("tracked_steps")) or foot.tracked_steps < count - 1:
			return false
		if not Take._vector(foot.get("min_y_mm"), 2):
			return false
		var low: float = foot.min_y_mm[0]
		var high: float = foot.min_y_mm[1]
		if low < -1.0 or high < low or high > 12.0 or high - low >= 1.0:
			return false
		var ranges = foot.get("contact_ranges")
		if not ranges is Array or ranges.size() != 1 or not Take._vector(ranges[0], 2):
			return false
		if ranges[0][0] != 0 or ranges[0][1] != count - 1:
			return false
	return true


static func _proof(item: Held, sheet: Dictionary, key: String, brace: bool) -> int:
	var entry: Dictionary = sheet[key]
	var data := Take.read(entry.report.path, entry.report.sha256)
	if not data.get("action") is String or data.action != key:
		return 0
	if not data.get("braced", false) is bool or data.get("braced", false) != brace:
		return 0
	if not data.get("graphical") is bool or not data.graphical:
		return 0
	for field in ["hold_sha256", "take_sha256", "calibration", "source", "motion"]:
		if not Take._digest(data.get(field)):
			return 0
	if data.hold_sha256 != item.stance_pin or data.take_sha256 != entry.take.sha256:
		return 0
	if data.calibration != item.stance.calibration or data.source != item.wearer.actor.source_digest:
		return 0
	if not data.get("result") is Dictionary:
		return 0
	var r: Dictionary = data.result
	if not r.get("display") is Dictionary or not r.get("contact") is Dictionary:
		return 0
	if not Take._digest(r.display.get("plan")) or r.display.plan != item.wearer.display.digest:
		return 0
	if not r.get("bake_ticks") is Array or not Take._integer(r.display.get("bakes"), 10001):
		return 0
	if not r.display.bakes or r.display.bakes != r.bake_ticks.size():
		return 0
	if not Take._scalar(r.get("relative_hand_error")) or r.relative_hand_error < 0 or r.relative_hand_error >= 0.0002:
		return 0
	if not Take._integer(r.get("poses"), Track.RATE * 10 + 2) or r.poses <= 1 or not _planted(r.contact, int(r.poses)):
		return 0
	if key == "idle":
		return Set._period(data, entry.take.sha256)
	if not data.get("donor") is String or data.donor != "hit-chest":
		return 0
	if not data.get("donor_action") is String or data.donor_action != "Hit_Chest":
		return 0
	return int(r.poses) - 1


func attach(item: Held, sheet: Dictionary, brace: bool, i: int, count: int) -> bool:
	if not valid(sheet) or sheet.stance != item.stance_pin or idle.gear or impact.gear:
		return false
	var period := _proof(item, sheet, "idle", brace)
	var short := _proof(item, sheet, "flinch", brace)
	var long := _proof(item, sheet, "stagger", brace)
	if period <= 0 or short <= 0 or long <= short:
		return false
	var actions := {"stance": sheet.stance, "flinch": sheet.flinch.take, "stagger": sheet.stagger.take}
	if not idle.attach(item, sheet.idle.take, period, i, count) or not impact.attach(item, actions):
		close()
		return false
	if roundi(impact.short.animation.length * Track.RATE) != short or \
			roundi(impact.long.animation.length * Track.RATE) != long:
		close()
		return false
	return true


func recall(level: int) -> void:
	demand = maxi(demand, level)
	if not returning:
		returning = true
		total = idle.begin_return()
		elapsed = 0


func retract(time: float, distance: float) -> bool:
	if elapsed < total:
		elapsed += 1
		if not idle.return_to_hold(float(elapsed) / total, time, distance):
			return false
	if elapsed == total:
		returning = false
		engaged = true
		# Always restore the real held clip before starting a new action.
		idle.gear.stance.begin()
		return idle.gear.sample(0.0, time, distance)
	return true


func resume(tick: int) -> void:
	engaged = false
	demand = 0
	offset = idle.seed + tick * idle.rate
	idle.phase = 0.0
	idle.displayed = 0.0


func close() -> void:
	impact.detach()
	idle.detach()
