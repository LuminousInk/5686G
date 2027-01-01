extends SceneTree

# Detached native predicate/dialogue qualification, NOT a current playable
# Inez actor or a physical trip. Existing Milepost9 physical release is
# independently qualified by the site fixture. No cast entry is in this draft.
const Content = preload("res://content_path.gd")
const Q := "side_inez_rescue"
const HISTORY := ["t_followed","pilot_accept","t_met","randy_inspect","randy_reactivate",
	"pilot_tag_found","pilot_clinic","t_lit","t_built","t_640","dealer_unlock","dealer_accept",
	"t_shown","dealer_ledger","dealer_teel","dealer_double","t_named","t_915","scout_unlock",
	"scout_accept","t_hired","scout_register_read"]
const RADIO := ["inez_radio_offer","inez_radio_record"]

class Session:
	extends RefCounted
	var bag := InventoryState.new()
	var progress := ProgressionState.new()
	var watch = null
	var director = null
	var news := News.new()
	var convoy := ConvoyState.new()
	var notices := []

	func data(id: String) -> Dictionary:
		return JSON.parse_string(FileAccess.get_file_as_string(Content.file(id+".json")))

	func notify(message: String) -> void:
		notices.append(message)

	func setup() -> void:
		news.setup(self)
		bag.setup(data("items/consumables_loot").items,{"caps":15,"food":2,"water":2,"ammo":24,"circuitry":9})
		progress.setup(data("perks/perks").perks)

var books := {}
var checks := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	checks+=1
	failed+=0 if ok else 1
	print("INEZ_RESCUE_PASS " if ok else "INEZ_RESCUE_FAIL ",label)

func book(id: String) -> DialogueResource:
	if not books.has(id):
		books[id]=Engine.get_singleton("DialogueManager").create_resource_from_text(
			FileAccess.get_file_as_string(Content.file("story/talk/"+id+".dialogue")))
	return books[id]

func line_at(id: String,key: String,story: Story) -> Variant:
	var resource := book(id)
	var line = await resource.get_next_dialogue_line(key,[{"story":story}])
	for record in resource.lines.values():
		record.erase("resource")
	return line

func visible(id: String,line,story: Story) -> Array:
	for i in 12:
		if not line:
			return []
		if not line.responses.is_empty():
			return Array(line.responses).filter(func(r):return r.is_allowed).map(func(r):return r.text)
		line=await line_at(id,line.next_id,story)
	return []

func choose(id: String,line,story: Story,words: String) -> Variant:
	for i in 12:
		if not line:
			return null
		for response in line.responses:
			if response.is_allowed and words in response.text:
				return await line_at(id,response.next_id,story)
		if not line.responses.is_empty():
			return null
		line=await line_at(id,line.next_id,story)
	return null

func make_story(session: Session,replay: Dictionary) -> Story:
	var story := Story.new(session)
	root.add_child(story)
	check(story.valid(replay),"prior real quest vocabulary replays "+str(replay.order.size()))
	story.restore(replay,[])
	return story

func state(steps: Array,privacy: String,extra := []) -> Dictionary:
	return {"order":steps,"marks":["first_watch","met_ticket","tag_read","teel_turned","inez_reported",privacy]+extra,
		"regard":{},"read":[],"tracked":"act1_timetable"}

func round_trip(story: Story,session: Session,expected: String) -> Story:
	var snap := story.snapshot()
	var stock := session.bag.stock.duplicate()
	var xp := session.progress.xp
	var restored := make_story(session,snap)
	check(restored.at(Q,expected) and restored.snapshot()==snap and stock==session.bag.stock and xp==session.progress.xp,
		"strict detached save replay "+expected+" without reward or state change")
	return restored

func run() -> void:
	for id in ["jo","inez","ticket"]:
		var resource := book(id)
		check(resource!=null and not resource.lines.is_empty(),"native book "+id+" compiles")
	if failed:
		quit(1)
		return
	var session := Session.new()
	session.setup()
	var stock: Dictionary = session.bag.stock.duplicate()
	var story := make_story(session,state(RADIO,"inez_gate"))
	check(story.at("act1_inez_radio","clue") and story.at(Q,"locked") and not story.can("inez_milepost_accept") and not story.can("inez_milepost_late"),
		"old #186 radio clue remains valid but no uncorroborated site")
	story=make_story(session,state(HISTORY+RADIO,"inez_gate"))
	check(story.can("inez_milepost_accept") and not story.can("inez_milepost_late") and story.at("act1_ranch_scout","road"),
		"actual register plus radio evidence opens optional Jo route")
	var order: Array = story.order.duplicate()
	var jo = await line_at("jo","start",story)
	jo=await choose("jo",jo,story,"Hollis heard")
	if jo:
		await choose("jo",jo,story,"Not yet")
	check(jo!=null and story.at(Q,"locked") and story.order==order,"ordinary Jo dialogue allows deferral without quest change")
	jo=await choose("jo",await line_at("jo","start",story),story,"Hollis heard")
	var accepted=await choose("jo",jo,story,"I'll check when")
	check(accepted!=null and story.at(Q,"road") and story.order.count("inez_milepost_accept")==1 and story.tracked=="act1_timetable" and session.news.head.title=="Inez Rios — Bring Her Home" and not session.news.head.done,
		"explicit native Jo offer records one side quest and actual News announcement; main tracker remains")
	story=round_trip(story,session,"road")
	check(not story.can("inez_found_camp") and not story.can("inez_found_home") and not story.can("inez_finish_private") and not story.has("gang_freed"),
		"no Inez recognition or report before existing release")
	var guarded = await line_at("inez","camp",story)
	check(guarded!=null and "Get the others out" in guarded.text and guarded.responses.is_empty(),
		"camp dialogue has no rescue action while pen uncleared")
	# Detached state-machine test of the existing native quest edges. This is
	# not a synthetic claim of a real encounter; the separate site test proved
	# the physical arrival/guards/pen. No direct gang_freed mark is injected.
	check(story.apply("scout_there") and story.apply("scout_free") and story.has("gang_freed") and story.at(Q,"search"),
		"existing release edge alone unlocks search, not a claimed Inez rescue")
	check(story.order.count("scout_free")==1 and story.order.count("inez_release_seen")==1 and not story.has("inez_identified") and not story.has("inez_return_confirmed"),
		"one existing reward/optional search edge; Inez still unconfirmed")
	var xp := session.progress.xp
	check(xp==200 and session.bag.stock==stock,"only existing arrival/release XP awarded, no new item/cap cost")
	story=round_trip(story,session,"search")
	var camp = await line_at("inez","camp",story)
	await choose("inez",camp,story,"I'll give you a minute")
	check(story.at(Q,"search") and not story.has("inez_identified"),"recognition may be deferred")
	camp=await choose("inez",await line_at("inez","camp",story),story,"Come home with us")
	check(camp!=null and story.at(Q,"home") and story.has("inez_identified") and not story.has("inez_return_confirmed") and not story.can("inez_home_confirm"),
		"explicit camp recognition not a home-return claim")
	story=round_trip(story,session,"home")
	# Detached witness of the existing automatic return condition. No physical
	# return is asserted here, and the normal owner save remains future work.
	story.mark("convoy_home")
	var home = await choose("inez",await line_at("inez","home",story),story,"Can I tell Mara")
	check(home!=null and story.at(Q,"report") and story.has("inez_return_confirmed"),
		"actual home dialogue must explicitly confirm return")
	story=round_trip(story,session,"report")
	var mara=await choose("ticket",await line_at("ticket","inez_return",story),story,"take her name off")
	check(mara!=null and story.at(Q,"returned_public") and story.has("inez_rescue_reported") and story.has("inez_return_public") and not story.has("inez_return_sealed"),
		"public-investigation path can close actual notice")
	check(not story.apply("inez_finish_private") and story.order.count("inez_finish_public")==1 and story.order.count("scout_free")==1 and session.progress.xp==xp and session.bag.stock==stock,
		"public report one-time, existing rescue/economy unchanged")
	story=round_trip(story,session,"returned_public")

	var late := Session.new()
	late.setup()
	var late_stock: Dictionary=late.bag.stock.duplicate()
	story=make_story(late,state(HISTORY+["scout_there","scout_free"]+RADIO,"inez_clinic",["convoy_home"]))
	var options := await visible("jo",await line_at("jo","start",story),story)
	check(options.any(func(v):return "Could that work gang" in v) and not options.any(func(v):return "Hollis heard a station" in v),
		"already-freed old save offers inquiry, not another camp raid")
	jo=await choose("jo",await line_at("jo","start",story),story,"Could that work gang")
	accepted=await choose("jo",jo,story,"I'll check in person")
	check(accepted!=null and story.at(Q,"search") and story.order.count("scout_free")==1 and not story.has("inez_identified"),
		"late lead searches released convoy without replaying pen")
	home=await choose("inez",await line_at("inez","home",story),story,"Mara kept your seat")
	check(home!=null and story.at(Q,"report") and story.has("inez_return_confirmed"),
		"late route requires explicit home recognition")
	options=await visible("ticket",await line_at("ticket","inez_return",story),story)
	check(options.any(func(v):return "Let it stay between us" in v) and not options.any(func(v):return "take her name off" in v),
		"private investigation cannot accidentally publish her name")
	mara=await choose("ticket",await line_at("ticket","inez_return",story),story,"Let it stay")
	check(mara!=null and story.at(Q,"returned_private") and story.has("inez_return_sealed") and not story.has("inez_return_public"),
		"private return resolved only by actual report choice")
	story=round_trip(story,late,"returned_private")
	check(late.bag.stock==late_stock and late.progress.xp==0 and not story.apply("inez_finish_private") and story.order.count("scout_free")==1 and story.order.count("inez_finish_private")==1,
		"old release replay never duplicates reward, stock, pen or Inez completion")
	session.news.free()
	late.news.free()
	print("INEZ_RESCUE_SOURCE_RESULT ",checks-failed,"/",failed,"; no current Inez cast or physical-play claim")
	quit(1 if failed else 0)
