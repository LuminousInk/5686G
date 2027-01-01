extends "res://tests/first_watch_inez_touch.gd"

# Use the Inez fixture's command with LONESTAR_TOUCH=1 and this script.
# Place every order straight from its pitch, then ask on a return visit.
# The two runs switch in opposite directions before the same dawn inquiry.
# Optionally set LONESTAR_FINAL_LEAD to a crew ID to check a specific delivery.
func night() -> bool:
	var state: ConvoyState = game.convoy
	var remember := path=="clinic"
	if not await visit("chair") or w.note.origin!="chair" or not "tap this cup" in w.note.body:
		return check(false,"find the captain’s cup after the handover")
	if not await pick("remember" if remember else "back") or not await visit("chair"):
		return false
	if not check(state.memorial==remember and ("remember" in w.note.actions)!=remember,"the bench remembers the bullet choice"):
		return false
	if not await pick("back"):
		return false
	var before := {}
	for item in CampLedger.NAMES:
		before[item] = w.ledger.count(item)
	var leads := ["ticket","nettie","lyle","deacon","pilar","vance"]
	if not remember:
		leads.reverse()
	var last := OS.get_environment("LONESTAR_FINAL_LEAD")
	if not last.is_empty():
		if last not in leads:
			return check(false,"unknown final lead "+last)
		leads.erase(last)
		leads.append(last)
	for id in leads:
		if not await order(id):
			return false
	if not check(state.heard==leads and state.route==leads.back() and state.day==1,"six leads, one provisional order"):
		return false
	for item in before:
		if w.ledger.count(item)!=before[item]:
			return check(false,"preview spent or granted "+item)
	if not await visit("fire") or not await pick("sleep"):
		return false
	if not check(w.note.origin=="rest" and w.note.actions.get("back")=="Review plans"
			and state.day==1 and state.route==leads.back(),"first-night dawn review offers a reversible decision"):
		return false
	if not await pick("back"):
		return false
	if not check(w.note.origin=="fire" and w.note.visible and w.note.actions.has("routes")
			and w.note.actions.has("trade") and w.note.actions.has("back")
			and state.day==1 and state.route==leads.back(),"review plans returns to the fire without closing or changing the order"):
		return false
	for item in before:
		if w.ledger.count(item)!=before[item]:
			return check(false,"returning to the plan spent or granted "+item)
	if not await pick("sleep") or not await pick("dawn"):
		return false
	for item in before:
		var ration := ConvoyState.SIZE if item in ["water","food"] else 0
		var cargo: int = ConvoyState.LOADS[leads.back()].get(item,0)
		if w.ledger.count(item)!=before[item]+cargo-ration:
			return check(false,"final dawn load for "+item)
	return check(state.day==2 and state.memorial==remember,state.route+" delivered once, seven rations spent")


func order(id: String) -> bool:
	var state: ConvoyState = game.convoy
	var lines: Dictionary = w.book.leads[id]
	var previous := state.route
	if not await visit(id):
		return false
	if w.chat.line=="deputy":
		await tap(KEY_E)
	if w.sub.words!=lines.memory:
		return check(false,id+" first memory")
	await tap(KEY_E)
	if w.sub.words!=lines.pitch or state.route!=previous or w.sub.answers.get("ask")!=lines.ask:
		return check(false,id+" hearing the pitch leaves the order alone")
	for item in ConvoyState.LOADS[id]:
		var word: String = CampLedger.NAMES[item].trim_prefix("L ")
		if word not in w.sub.words.to_lower():
			return check(false,id+" missing supply before decision "+word)
	if not await pick("plan") or not check(w.sub.words==lines.route and state.route==id and state.tracked=="fire",id+" direct order gets a response"):
		return false
	await tap(KEY_E)
	if not await visit(id) or w.sub.words!=lines.echo or not await pick("ask") or w.sub.words!=lines.answer:
		return check(false,id+" ask from the return line")
	if not await pick("plan"):
		return false
	var cargo := CampLedger.describe(ConvoyState.LOADS[id])
	var destination: String = w.chat.Cast.CLAIMS[id][1]
	if not check(w.note.origin=="fire" and w.note.heading==destination and cargo in w.note.numbers,id+" repeat order previews the promised load"):
		return false
	return await pick("back")


func inquiry() -> bool:
	return await super.inquiry() and check(game.convoy.memorial==(path=="clinic"),"bullet choice survives both investigation reloads")
