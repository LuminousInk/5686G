extends RefCounted

const Cast = preload("res://first_watch/story/roster.gd")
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
			# The actual appointed deputy can take the exact existing work
			# order. The quote is still the current shared ledger's quote.
			if w.game.convoy.profile.deputy=="deacon" and w.ledger.requirement("defense").is_empty():
				answers.delegate_defense = "Order Deacon to build it"
		elif line not in ["defense_needed","defense_ready"] and (not w.game.story.has("raid_prologue") or line=="gate_report"):
			answers.prepare = w.book.leads[person].defense_ask
	if person=="ticket":
		answers.trade = "What do we have to trade?"
	answers.bye = "I’ll be back."
	w.sub.speak(person,text,"","bye",answers)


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
		"delegate_defense":
			# Close the dialogue before invoking the real existing paid build
			# path. Never charge or complete it here; Field owns that transaction.
			var appointed: bool = person=="deacon" and w.game.convoy.first_night() and w.game.convoy.profile.deputy=="deacon"
			var built: bool = "defense" in w.game.convoy.fixed
			var ready: bool = appointed and not built and w.ledger.requirement("defense").is_empty()
			close()
			if ready:
				w.field.fix("defense")
			elif appointed and not built:
				w.field.project("defense")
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
