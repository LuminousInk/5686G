extends RefCounted

const Cast = preload("res://first_watch/story/roster.gd")
const Posts = preload("res://first_watch/story/posts.gd")
var w
var person := ""
var line := ""
var queue := []
var text := ""
var final := false
var remaining := .0
var answers := {}


func open(director, id: String) -> void:
	w = director
	person = id
	final = false
	w.freeze()
	w.portrait.meet(id)
	var record: ConvoyState = w.game.convoy
	queue = []
	if record.profile.deputy==id and not w.game.story.has("deputy_"+person):
		queue.append("deputy")
	if id in record.heard:
		queue.append("echo")
	else:
		queue.append_array(["memory","pitch"])
	_next()


func _next() -> void:
	answers.clear()
	line = queue.pop_front()
	if line=="inez_watch_report":
		# Original report establishes the missing survivor and northbound
		# tracks. The existing actual public/private search choice is at dawn.
		text = "Inez was still calling names from their truck at the bridge. The tracks went north. That's not an address. Find me at dawn: Deacon can ask the drivers, or Vance can check her records in private. Tonight, keep the others alive."
	elif line=="ration_report":
		text = ration_report()
	else:
		text = w.book.leads[person][line]
	if line=="deputy":
		w.game.story.mark("deputy_"+person)
	if line=="pitch":
		if w.ledger.listen(person):
			w.game.story.mark("met_"+person)
			w.cue("discover")
			w.checkpoint()
	w.portrait.speech(true)
	remaining = w.voice.say(w.camp.actors[person],person+"_"+line,text)
	if queue or final:
		w.sub.speak(person,text,"Leave" if final else "Continue","bye")
		return
	if line=="ration_report":
		if ration_locker_ready():
			answers.track_rations = "Show me the ration locker"
		answers.trade = "View the actual supply lots"
		if inez_watch_due():
			answers.inez_watch = "What about Inez?"
		# If the returning Mara hub yielded its repeat-lead button to this
		# report, keep that existing prompt here as well.
		if person in w.game.convoy.heard:
			answers.again = "Tell me about the "+Cast.CLAIMS[person][3].to_lower().trim_prefix("a ")+"."
		answers.bye = "I’ll be back."
		w.sub.speak(person,text,"","bye",answers)
		return
	if line=="inez_watch_report":
		if w.camp.usable("fire"):
			answers.track_inez_fire = "Show me the campfire"
		if person in w.game.convoy.heard:
			answers.again = "Tell me about the "+Cast.CLAIMS[person][3].to_lower().trim_prefix("a ")+"."
		if ration_report_due():
			answers.rations = "How are our rations?"
		answers.trade = "What do we have to trade?"
		answers.bye = "I’ll be back."
		w.sub.speak(person,text,"","bye",answers)
		return
	if line!="answer":
		answers.ask = w.book.leads[person].ask
	# One follow-up after the existing authored answer: keep the original
	# voiced lines and all other choices intact. This one is caption-only
	# through Voice.say's existing missing-clip reading/performance timing.
	if line=="answer" and w.book.leads[person].has("motive_ask") and w.book.leads[person].has("motive"):
		answers.reason = w.book.leads[person].motive_ask
	if line=="echo":
		answers.again = "Tell me about the "+Cast.CLAIMS[person][3].to_lower().trim_prefix("a ")+"."
	answers.plan = plan_label(person,w.game.convoy.route)
	# After hearing the reason for a faction lead, optionally walk to the
	# corresponding real camp work site. No faction aid before the real visit.
	if line=="motive":
		var site := motive_work_site()
		if not site.is_empty():
			answers.prepare_site = "Show me "+Posts.label(site).to_lower()
	# Deacon reacts to the actual cleared gate, not a preview or a failed
	# attempt. This remains optional and respects the existing route choice.
	if person=="deacon" and line!="gate_report" and w.game.convoy.first_night() and w.game.story.has("raid_prologue") and w.book.leads[person].has("gate_report"):
		answers.gate = w.book.leads[person].gate_report_ask
	# Before the gate fight, ask how to prepare. After the fight this is
	# offered from Deacon's existing gate report so the phone never gains
	# a sixth choice. The built/unbuilt reply reads the real crew ledger.
	if person=="deacon" and w.game.convoy.first_night() and w.book.leads[person].has("defense_ask"):
		if line=="defense_needed" and "defense" not in w.game.convoy.fixed:
			answers.track_defense = "Show me the barricade site"
		elif line not in ["defense_needed","defense_ready"] and (not w.game.story.has("raid_prologue") or line=="gate_report"):
			answers.prepare = w.book.leads[person].defense_ask
	# Role-specific real orders reuse one transaction path and the same
	# dynamic ledger quote; no free build or new crew reward.
	var job := deputy_work()
	if job=="truck" or (job=="defense" and line=="defense_needed"):
		if w.ledger.requirement(job).is_empty():
			answers.delegate_work = "Order Pilar to repair the truck" if job=="truck" else "Order Deacon to build it"
		elif job=="truck":
			answers.review_work = "Review the truck work order"
	if person=="ticket":
		answers.trade = "What do we have to trade?"
		if ration_report_due():
			# On phone keep the existing five-choice limit. The repeat-lead
			# option remains reachable from the new report instead.
			if answers.size()>=4 and answers.has("again"):
				answers.erase("again")
			if answers.size()<4:
				answers.rations = "How are our rations?"
		# The report already offers Inez if the actual ration/gate option
		# is present. Otherwise show her directly without a sixth choice.
		if inez_watch_due() and not answers.has("rations"):
			if answers.size()>=4 and answers.has("again"):
				answers.erase("again")
			if answers.size()<4:
				answers.inez_watch = "What about Inez?"
	answers.bye = "I’ll be back."
	w.sub.speak(person,text,"","bye",answers)


# The first signed night can remember the real missing survivor without
# starting the actual Day2 Inez search before its authored gate.
func inez_watch_due() -> bool:
	return person=="ticket" and w.game.convoy.first_night() and not w.game.yard.defense.active and not w.game.story.has("inez_reported")


# Mara is the real quartermaster. The report is a local optional caption,
# reading current shared supplies after a real gate victory or shortage.
# No claim of a radio call, automatic restock or extra resource.
func ration_report_due() -> bool:
	return person=="ticket" and w.game.convoy.first_night() and not w.game.yard.defense.active and (w.game.story.has("raid_prologue") or w.ledger.count("water")<ConvoyState.SIZE or w.ledger.count("food")<ConvoyState.SIZE)


func ration_locker_ready() -> bool:
	return ration_report_due() and (w.ledger.count("water")<ConvoyState.SIZE or w.ledger.count("food")<ConvoyState.SIZE) and w.camp.usable("locker") and w.game.bag.accepts(ConvoyState.FINDS.locker)


func ration_report() -> String:
	var water: int = w.ledger.count("water")
	var food: int = w.ledger.count("food")
	var missing_water := maxi(0,ConvoyState.SIZE-water)
	var missing_food := maxi(0,ConvoyState.SIZE-food)
	var report := "Gate's clear. " if w.game.story.has("raid_prologue") else "Count the crates with me. "
	report += "Seven of us. We have %d water, %d food. " % [water,food]
	if missing_water or missing_food:
		report += "Before restock: need %d water and %d food for one full dawn. " % [missing_water,missing_food]
		report += "Our locker still has a load." if ration_locker_ready() else "Let's check the store before we sleep."
	else:
		report += "That's at least one full dawn from what we hold. Keep the rest for the road."
	return report


# The existing faction aid table also identifies the physical preparation
# each companion cares about. This only selects the local ordinary interaction.
func motive_work_site() -> String:
	if not w.game.convoy.first_night() or w.game.yard.defense.active or person not in w.game.convoy.heard or not CampLedger.ROUTE_AID.has(person):
		return ""
	var site: String = CampLedger.ROUTE_AID[person].job
	if site=="reactor" and "randy" not in w.game.convoy.fixed:
		site = "randy"
	return site if w.camp.posts.has(site) and w.camp.usable(site) else ""


# Only the actual signed deputy can act for the player's existing commission.
func deputy_work() -> String:
	if not w.game.convoy.first_night() or w.game.convoy.profile.deputy!=person:
		return ""
	var job: String = {"deacon":"defense","pilar":"truck"}.get(person,"")
	return job if not job.is_empty() and job not in w.game.convoy.fixed else ""


# Choosing a different lead replaces one order, never sends a second crew.
static func plan_label(id: String, current: String) -> String:
	if current==id:
		return "What will you bring back?"
	var destination: String = Cast.CLAIMS[id][1]
	return "Mark "+destination+" for tomorrow." if current.is_empty() else "Switch to "+destination+" tomorrow."


func advance(id: String) -> void:
	if id=="bye":
		close()
		return
	if id in ["advance","play"]:
		if queue:
			_next()
		elif final:
			close()
		return
	if not answers.has(id):
		return
	match id:
		"again": queue = ["pitch"]
		"ask": queue = ["answer"]
		"reason": queue = ["motive"]
		"gate": queue = ["gate_report"]
		"inez_watch":
			if not inez_watch_due():
				close()
				return
			queue = ["inez_watch_report"]
		"track_inez_fire":
			var available: bool = inez_watch_due() and w.camp.usable("fire")
			close()
			if available:
				w.game.convoy.tracked = "fire"
				w.notice("Tracking   /   "+Posts.label("fire"))
			return
		"rations":
			if not ration_report_due():
				close()
				return
			queue = ["ration_report"]
		"track_rations":
			# Revalidate the actual original loot and room on explicit choice.
			# No credit until the player reaches it and accepts the normal pickup.
			var ready := ration_locker_ready()
			close()
			if ready:
				w.game.convoy.tracked = "locker"
				w.notice("Tracking   /   "+Posts.label("locker"))
			return
		"prepare_site":
			var site := motive_work_site()
			close()
			if not site.is_empty():
				w.game.convoy.tracked = site
				w.notice("Tracking   /   "+Posts.label(site))
			return
		"prepare":
			queue = ["defense_ready" if "defense" in w.game.convoy.fixed else "defense_needed"]
		"track_defense":
			# Explicit player choice, same existing real work-order pin.
			# No automatic building, payment, route or day change.
			if "defense" not in w.game.convoy.fixed:
				w.game.convoy.tracked = "defense"
				close()
				w.notice("Tracking   /   South barricade")
			else:
				close()
			return
		"review_work":
			# Reviewing never charges even if materials just became available.
			var job := deputy_work()
			close()
			if not job.is_empty():
				w.field.project(job)
			return
		"delegate_work":
			# Close the dialogue before invoking the same real work order.
			# Recheck actual appointment, built state and current cost;
			# Field owns the transaction and displays its actual result.
			var job := deputy_work()
			var ready: bool = not job.is_empty() and w.ledger.requirement(job).is_empty()
			var deputy: String = person
			close()
			if ready:
				w.field.fix(job,deputy)
			elif not job.is_empty():
				w.field.project(job)
			return
		"plan":
			if w.game.convoy.route==person:
				close()
				w.field.show_fire()
				return
			if w.ledger.choose(person):
				w.checkpoint()
				w.cue("plan")
				final = true
				queue = ["route"]
			else:
				close()
				return
		"trade":
			close()
			w.field.trade()
			return
		_: return
	_next()


func tick(delta: float) -> void:
	if remaining<=0.:
		return
	remaining -= delta
	if remaining<=.42:
		w.portrait.speech(false)
	if remaining<=0. and queue:
		_next()


func close() -> void:
	if final:
		w.notice("Tomorrow   /   "+Cast.CLAIMS[person][1])
	elif person in w.game.convoy.heard:
		w.notice(Cast.CLAIMS[person][0]+"   /   "+Cast.CLAIMS[person][1])
	person = ""
	final = false
	queue.clear()
	w.voice.stop()
	w.portrait.close()
	w.back_out()
