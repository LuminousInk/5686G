extends SceneTree

# Native Dialogue Manager against the real Story/quest vocabulary and a
# disposable inventory. This isolates text and choice predicates; no claim
# of a physical Temple visit, campaign save, or newly implemented service.
const Content = preload("res://content_path.gd")

class Session:
	extends RefCounted
	var bag := InventoryState.new()
	var progress := ProgressionState.new()

	func data(id: String) -> Dictionary:
		return JSON.parse_string(FileAccess.get_file_as_string(Content.file(id+".json")))

var failed := 0
var checks := 0
var books := {}

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	failed += 0 if ok else 1
	print("TEMPLE_HUB_PASS " if ok else "TEMPLE_HUB_FAIL ",message)

func book(id: String) -> DialogueResource:
	if not books.has(id):
		books[id] = Engine.get_singleton("DialogueManager").create_resource_from_text(
			FileAccess.get_file_as_string(Content.file("story/talk/"+id+".dialogue")))
	return books[id]

func read_line(id: String, key: String, story: Story) -> Variant:
	var resource := book(id)
	var line = await resource.get_next_dialogue_line(key,[{"story":story}])
	for record in resource.lines.values():
		record.erase("resource")
	return line

func choices(line) -> Array:
	if not line:
		return []
	return Array(line.responses).filter(func(r):return r.is_allowed).map(func(r):return r.text)

func next_text(id: String, title: String, story: Story) -> String:
	var line = await read_line(id,title,story)
	if not line:
		return ""
	var next = await read_line(id,line.next_id,story)
	return String(line.text)+"\n"+String(next.text) if next else String(line.text)

func run() -> void:
	var session := Session.new()
	session.bag.stock = {"caps":10}
	var story := Story.new(session)
	root.add_child(story)
	for id in ["cass","rusk","lottie","mabel"]:
		var resource := book(id)
		check(resource!=null and not resource.lines.is_empty(),"native book compiles "+id)
	if failed:
		quit(1)
		return
	var c = await read_line("cass","start",story)
	check("What do you haul?" in choices(c),"Cass existing ordinary haul question")
	var text := await next_text("cass","haul",story)
	check("goat" in text and "Hollis on Second Street" in text and "depot" in text,"Cass retains haul characterization and points to current Temple radio/depot")
	text = await next_text("cass","case",story)
	check("Ninety caps" in text and "doctor at the yard" in text,"Cass retains exact existing medical tradeoff and clarifies Vance alternative")
	story.mark("origin_settlers")
	var line = await read_line("cass","waybill",story)
	var visible := choices(line)
	check(not visible.any(func(v): return "[Driver]" in v or "[Settlers]" in v) and visible.any(func(v):return "[10 Caps]" in v),"Settlers origin alone does not expose driver response; paid choice unchanged")
	var driver := Story.new(session)
	root.add_child(driver)
	driver.mark("origin_religious")
	driver.mark("was_driver")
	line = await read_line("cass","waybill",driver)
	visible = choices(line)
	check(visible.any(func(v):return "[Driver]" in v and "Every driver" in v) and not visible.any(func(v):return "[Settlers]" in v),"driver response correct independent of origin")
	var r = await read_line("rusk","start",story)
	check("Anything I should know about the town?" in choices(r),"Marshal's original accessible town question")
	text = await next_text("rusk","town",story)
	check("Tip Mabel" in text and "Katy Machine Works" in text and "freight depot" in text and "Hollis fixes radios on Second" in text and "Vance back at the yard" in text,"Marshal gives real existing local services, no promised drugstore healing")
	var l = await read_line("lottie","start",story)
	check("Anyone staying?" in choices(l),"Railhead's original accessible question")
	text = await next_text("lottie","staying",story)
	check("Room Six" in text and "room book" in text and story.has("asked_lottie"),"Lottie retains room clue and original asked mark")
	var m = await read_line("mabel","start",story)
	check("What do people here think of the yard?" in choices(m),"Mabel's original accessible question")
	text = await next_text("mabel","yard",story)
	check("Loud neighbors" in text and "Blackland's cold room" in text and "not another flag" in text,"Mabel connects existing cold store and town's practical interest without forced faction")
	check(session.bag.stock=={"caps":10} and story.order.is_empty() and driver.order.is_empty() and story.flags.is_empty() and driver.flags.is_empty(),"information and predicate checks never advance quests or transfer stock")
	print("TEMPLE_HUB_SOURCE_RESULT ",checks-failed,"/",failed)
	quit(1 if failed else 0)
