extends RefCounted
## One pinned sweep and one checked contact per loadout. A partial set
## cannot be used to substitute another weapon or skip a wearer.

const Arsenal = preload("res://tests/mutant_lab/arsenal.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const Line = preload("res://tests/mutant_lab/lineup_source.gd")
const Track = preload("res://tests/mutant_lab/sweep_track.gd")
const FORMAT := "mutant-lab-sweeps-1"
const FIELDS := ["format", "arsenal", "stance", "take", "report", "rows"]
var tracks: Array[Track] = []
var ready := false


static func valid(plan: Dictionary) -> bool:
	if plan.size() != FIELDS.size() or not plan.has_all(FIELDS):
		return false
	if not plan.format is String or plan.format != FORMAT or not Take._digest(plan.stance):
		return false
	for ref in [plan.arsenal, plan.take, plan.report]:
		if not Line._reference(ref):
			return false
	if not plan.rows is Array or plan.rows.size() < 2 or plan.rows.size() > Line.MAX_COUNT:
		return false
	var pins := {}
	for row in plan.rows:
		if not row is Dictionary or not Take._digest(row.get("loadout")) or pins.has(row.loadout):
			return false
		pins[row.loadout] = true
	return true


static func length_of(plan: Dictionary, proof: Dictionary) -> int:
	if not proof.get("action") is String or proof.action != "sweep" or not proof.get("result") is Dictionary:
		return -1
	if not proof.get("graphical") is bool or not proof.graphical:
		return -1
	if not Take._digest(proof.get("take_sha256")) or proof.take_sha256 != plan.take.sha256:
		return -1
	if not Take._digest(proof.get("hold_sha256")) or proof.hold_sha256 != plan.stance:
		return -1
	var result: Dictionary = proof.result
	if not result.get("contact") is Dictionary or not result.get("display") is Dictionary:
		return -1
	if not Take._integer(result.display.get("bakes"), 10001) or result.display.bakes < 1:
		return -1
	if not Take._scalar(result.contact.get("hz")) or result.contact.hz != Track.RATE:
		return -1
	if not Take._scalar(result.get("relative_hand_error")) or result.relative_hand_error >= 0.0002:
		return -1
	if not Take._integer(result.get("poses"), Track.RATE * 10 + 2) or not result.get("carrier") is Array:
		return -1
	if result.poses != result.carrier.size() or (int(result.poses) - 1) % Track.STEP:
		return -1
	return int(result.poses) - 1


func mount(squad: Arsenal, pin: String, plan: Dictionary) -> bool:
	if ready or not squad or not valid(plan) or plan.arsenal.sha256 != pin:
		return false
	var report := Take.read(plan.report.path, plan.report.sha256)
	var ticks := length_of(plan, report)
	if ticks <= 0 or plan.rows.size() != squad.items.size():
		return false
	for i in squad.items.size():
		var gear := squad.items[i]
		var track := Track.new()
		if plan.stance != gear.stance_pin or not track.attach(gear, plan.rows[i], plan.take, ticks):
			close()
			return false
		tracks.append(track)
	ready = true
	return true


func close() -> void:
	for track in tracks:
		track.detach()
	tracks.clear()
	ready = false
