extends "res://tests/first_watch_inez_touch.gd"

# Actual normal Inez opening, Mara offer and checkpoint routes. Hollis contact
# is a focused dialogue fixture on the existing Temple actor (no claim of a
# physical road traversal). Run separately with LONESTAR_INEZ=gate and clinic.
const RADIO_QUEST := "act1_inez_radio"

func inquiry() -> bool:
	var story = game.story
	if not check(story.at(RADIO_QUEST,"locked") and not story.can("inez_radio_offer") and not story.can("inez_radio_record"),"Inez radio job locked before investigation"):
		return false
	if not await super.inquiry():
		return false
	var stock: Dictionary = game.bag.stock.duplicate()
	var profile: Dictionary = game.convoy.profile.duplicate(true)
	var route: String = game.convoy.route
	var order: Array = story.order.duplicate()
	var before: Dictionary = story.snapshot()
	if not check(story.valid(before) and story.can("inez_radio_offer") and not story.can("inez_radio_record"),"reported branch can offer Temple lead; old checkpoint replay valid"):
		return false
	if not await visit("ticket") or not await choose("Hollis in Temple") or not await finish():
		return false
	if not check(story.at(RADIO_QUEST,"temple") and story.has("inez_radio_assigned") and not story.can("inez_radio_offer") and story.can("inez_radio_record") and story.order==order+["inez_radio_offer"],"ordinary Mara offer opens one Temple lead"):
		return false
	await tap(KEY_F5)
	await tap(KEY_F9)
	if not check(w.overlay.report=="Checkpoint loaded" and story.at(RADIO_QUEST,"temple") and story.can("inez_radio_record"),"Temple lead survives ordinary save and reload"):
		return false

	# The existing authored actor and real dialogue compiler/response screen
	# are used directly in this narrow fixture; player position is never set.
	var actor = game.people.find("hollis")
	if not check(is_instance_valid(actor) and game.conversation.start("hollis",actor),"existing Hollis actor and native dialogue book"):
		return false
	for i in 4:
		await process_frame
	if not await choose("Mara sent me") or not await choose("Not yet") or not await finish():
		return false
	if not check(story.at(RADIO_QUEST,"temple") and not story.has("inez_radio_lead") and story.order==order+["inez_radio_offer"],"deferral records no radio lead"):
		return false
	if not check(game.conversation.start("hollis",actor),"reopen actual Hollis fixture"):
		return false
	for i in 4:
		await process_frame
	if not await choose("Mara sent me"):
		return false
	# Native dialogue text/conditions differ by the preserved agency choice.
	var heard := ""
	for i in 5:
		heard += game.modal
		if not Talk.options(game).is_empty():
			break
		await tap(KEY_1)
	if not check(("without putting her name" if path=="gate" else "between you and your doctor") in heard,"ordinary Hollis reply preserves investigation privacy"):
		return false
	if not await choose("Log that station") or not await finish():
		return false
	if not check(story.at(RADIO_QUEST,"clue") and story.has("inez_radio_lead") and not story.can("inez_radio_record") and story.order==order+["inez_radio_offer","inez_radio_record"],"one radio lead logged, no repeat edge"):
		return false
	if not check("Inez is still missing" in story.objective(RADIO_QUEST) and game.bag.stock==stock and game.convoy.profile==profile and game.convoy.route==route,"missing survivor remains missing; stock and convoy unchanged"):
		return false
	await tap(KEY_F5)
	var data := SaveManager.decode(FileAccess.get_file_as_string(ConvoyState.SLOT))
	if not check(not data.is_empty() and data.runtime.story.order==story.order and story.valid(data.runtime.story),"radio lead exact history on disk"):
		return false
	await tap(KEY_F9)
	if not check(w.overlay.report=="Checkpoint loaded" and story.at(RADIO_QUEST,"clue") and not story.can("inez_radio_record") and game.bag.stock==stock,"reload preserves one recorded lead and no charge"):
		return false
	print("INEZ_TEMPLE_RADIO_PASS ",path," ordinary Mara and save; isolated Hollis dialogue, no road traversal or rescue")
	return true
