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


# Read only the existing normal Plan's resulting Day1 cue; no added inputs.
const CuePrefs = preload("res://first_watch/ui/preferences.gd")
const CuePosts = preload("res://first_watch/story/posts.gd")
const CueDisplay = preload("res://first_watch/ui/display.gd")
const CueLayout = preload("res://first_watch/ui/wayfinding_layout.gd")


func observe_tracked_fire(id: String) -> bool:
	var state: ConvoyState = game.convoy
	var unheard: int = ConvoyState.CREW.size()-state.heard.size()
	if unheard not in [5,1,0]:
		return true
	var snapshot := state.snapshot()
	var checkpoint := FileAccess.get_sha256(ConvoyState.SLOT)
	var stock := {}
	for item in CampLedger.NAMES:
		stock[item] = w.ledger.count(item)
	for i in 30:
		if not w.busy() and w.overlay.visible and w.overlay.pin=="fire":
			break
		await process_frame
	for i in 3:
		await process_frame
	if not check(not w.busy() and w.overlay.visible and w.overlay.pin=="fire" and state.first_night() and state.route==id and state.tracked=="fire" and CuePrefs.options.guidance,
			"ordinary selected route and tracked fire settled with guidance enabled"):
		return false
	if not check(state.snapshot()==snapshot and FileAccess.get_sha256(ConvoyState.SLOT)==checkpoint,
			"cue observation preserves the selected route and checkpoint"):
		return false
	for item in stock:
		if not check(w.ledger.count(item)==stock[item],"cue observation preserves "+item):
			return false
	var expected := "Return to the campfire"
	if unheard>0:
		expected = "%d lead%s left / Or go to the fire" % [unheard,"" if unheard==1 else "s"]
	if w.overlay.route_blocked:
		if not check(w.overlay.guidance_hint=="Find a clear approach to "+CuePosts.label("fire") and not w.overlay.position_3d.is_finite() and w.overlay.remaining==0.,"blocked fire preserves truthful approach cue"):
			return false
		return check(false,"HOLD optional fire cue not witnessed: genuine physical obstruction")
	if not check(w.overlay.guidance_hint==expected,
			"tracked fire cue for %d unheard: %s" % [unheard,expected]):
		return false
	var thumbs: Thumbs = game.front.thumbs
	var cards: Dictionary = w.overlay.layout.cards
	var viewport := Rect2(Vector2.ZERO,w.overlay.size)
	if not check(is_instance_valid(thumbs) and thumbs.visible and not thumbs.pads.is_empty(),
			"ordinary live touch layout available"):
		return false
	var cue_ids: Array[String] = []
	for card_id in cards:
		var card: Dictionary = cards[card_id]
		var bounds: Rect2 = card.rect
		if not check(bounds.has_area() and viewport.encloses(bounds),"live card inside viewport: "+str(card_id)):
			return false
		for button in thumbs.pads:
			var radius: float = button.r*1.18
			if bounds.intersects(Rect2(button.at-Vector2.ONE*radius,Vector2.ONE*radius*2.)):
				return check(false,"live card overlaps touch pad: "+str(card_id))
		if card_id in ["guide","bearing"] and expected in str(card.words):
			cue_ids.append(card_id)
	if not check(cue_ids.size()==1,"tracked fire has one actual visible guide/bearing"):
		return false
	var cue: Dictionary = cards[cue_ids[0]]
	var rect: Rect2 = cue.rect
	var label: Rect2 = cue.label
	var px: int = cue.px
	if not check(label.has_area() and rect.encloses(label) and px>0,"actual cue label reserved"):
		return false
	var measured: Vector2 = CueDisplay.BODY.get_multiline_string_size(cue.words,HORIZONTAL_ALIGNMENT_CENTER,label.size.x,px,-1,CueLayout.BREAKS)
	if not check(measured.x<=label.size.x and measured.y<=label.size.y,"actual cue native font wrap fits label"):
		return false
	for card_id in cards:
		if card_id!=cue_ids[0] and rect.intersects(cards[card_id].rect):
			return check(false,"actual cue overlaps another HUD card")
	print("OPTIONAL_FIRE_CUE_PUBLIC_LAYOUT ",root.size," unheard=",unheard," words=",cue.words," label=",label," measured=",measured," pads=",thumbs.pads.size())
	return true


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
	if not await observe_tracked_fire(id):
		return false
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
