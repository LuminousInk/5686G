extends SceneTree
# Focused actual DialogueManager/Story/QuestEngine/Inventory APIs using valid
# historical report receipt in isolated memory, not a live campaign or
# a claim to replay Mr. Handy physically. Full ordinary route separately.
const Content=preload("res://content_path.gd")
const Q:="act1_pilot_light"
class NewsRecorder:
	extends RefCounted
	var events:Array=[]
	func quest(title:String,objective:String,finished:bool) -> void:
		events.append([title,objective,finished])
class Session:
	extends RefCounted
	var bag:=InventoryState.new()
	var progress:=ProgressionState.new()
	var news:=NewsRecorder.new()
	var director=null
	var notices:Array[String]=[]
	func data(id:String) -> Dictionary:
		return JSON.parse_string(FileAccess.get_file_as_string(Content.file(id+".json")))
	func notify(message:String) -> void:
		notices.append(message)

var checks:=0
var failures:=0
var session:Session
var story:Story
var book:DialogueResource

func _initialize() -> void:run.call_deferred()

func check(ok:bool,label:String) -> bool:
	checks+=1
	failures+=0 if ok else 1
	print("PILOT_ATOMIC ","PASS " if ok else "FAIL ",label)
	return ok

func reset_case(caps:int,circuitry:int,mechanic:bool) -> bool:
	session.bag=InventoryState.new()
	session.progress=ProgressionState.new()
	session.news.events.clear()
	session.notices.clear()
	session.progress.setup(session.data("perks/perks").perks)
	if mechanic:
		session.progress.gain(100)
		if not session.progress.pick("junkyard_mechanic"):return false
	var stock:Dictionary={}
	if caps>0:stock.caps=caps
	if circuitry>0:stock.circuitry=circuitry
	if not session.bag.setup(session.data("items/consumables_loot").items,stock):
		return false
	var old:Dictionary={"order":["pilot_accept","pilot_tag_found"],"marks":["tag_read"],"regard":{},"read":[],"tracked":Q}
	return story.valid(old) and story.replay(old,false) and story.at(Q,"report") and not story.has("both_promised")

func receipt() -> Dictionary:
	return {"stock":session.bag.stock.duplicate(true),"story":story.snapshot(),"xp":session.progress.xp,"rep":story.reputation.duplicate(true),"flags":story.flags.duplicate(true),"stage":story.quests[Q].stage}

func read_line(id:String) -> Variant:
	if id.is_empty():return null
	var line=await book.get_next_dialogue_line(id,[{"story":story}])
	for record in book.lines.values():record.erase("resource")
	return line

func offer() -> Variant:
	var line=await read_line("report")
	for i in 8:
		if line==null or not line.responses.is_empty():return line
		line=await read_line(line.next_id)
	return null

func option(line,price:int) -> DialogueResponse:
	if line!=null:
		for r in line.responses:
			if r.is_allowed and (("[6 Circuitry]" in r.text) if price==6 else ("[Junkyard Mechanic, 3 Circuitry]" in r.text)):
				return r
	return null

func success(mechanic:bool) -> bool:
	var price:=3 if mechanic else 6
	if not reset_case(20,price,mechanic):return false
	var prior:=receipt()
	var xp:int=session.progress.xp
	var line=await offer()
	var response:=option(line,price)
	if not check(response!=null and option(line,6 if mechanic else 3)==null and receipt()==prior,"actual native quote correct/read-only "+str(price)):return false
	var result=await read_line(response.next_id)
	if not check(result!=null and result.text=="Huh." and story.pilot_rewire_succeeded() and story.at(Q,"both_running") and session.bag.count("circuitry")==0 and session.bag.count("caps")==50 and session.progress.xp==xp+110 and story.rep("roundhouse")==2 and story.rep("lone_star")==2 and story.order.count("pilot_rewire")==1 and story.has("both_promised"),"actual one atomic "+str(price)+" circuitry +30 caps +110XP exact quest history"):return false
	await read_line(result.next_id)
	var after:=receipt()
	result=await read_line(response.next_id)
	if not check(result!=null and "No rewire" in result.text and not story.pilot_rewire_succeeded() and receipt()==after,"stale repeated compiled response denied without another reward or debit"):return false
	var historical:Dictionary=story.snapshot()
	if not check(story.valid(historical) and story.replay(historical,false) and receipt()==after,"historical exact replay keeps caps/material/XP and one edge; no repay"):return false
	return true

func run() -> void:
	var scratch:=OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if not OS.has_feature("editor") or scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/") or FileAccess.file_exists(ConvoyState.SLOT):
		quit(2);return
	session=Session.new()
	story=Story.new(session)
	root.add_child(story)
	book=Engine.get_singleton("DialogueManager").create_resource_from_text(FileAccess.get_file_as_string(Content.file("story/talk/ticket.dialogue")))
	if not check(book!=null and not book.lines.is_empty(),"actual ticket book compiles"):quit(1);return
	if not await success(false) or not await success(true):quit(1);return
	if not reset_case(99999,6,false):quit(1);return
	var prior:=receipt()
	var line=await offer()
	if not check(option(line,6)==null and option(line,3)==null and not story.apply("pilot_rewire") and receipt()==prior,"full cap stack hides and rejects direct rewire, no precharge"):quit(1);return
	if not reset_case(99969,6,false):quit(1);return
	line=await offer()
	var response:=option(line,6)
	if not check(response!=null and session.bag.exchange({"caps":1}),"capture valid quote then less than30 cap room"):quit(1);return
	prior=receipt()
	var denied=await read_line(response.next_id)
	if not check(denied!=null and "No rewire" in denied.text and receipt()==prior and not story.pilot_rewire_succeeded(),"stale caps capacity leaves entire transaction unchanged"):quit(1);return
	if not reset_case(20,6,false):quit(1);return
	response=option(await offer(),6)
	if not check(response!=null and session.bag.exchange({"circuitry":-3}),"capture valid quote then unrelated material spend"):quit(1);return
	prior=receipt()
	denied=await read_line(response.next_id)
	if not check(denied!=null and "No rewire" in denied.text and receipt()==prior and not story.pilot_rewire_succeeded(),"stale standard underfunded never loses remaining3"):quit(1);return
	if not reset_case(20,3,true):quit(1);return
	response=option(await offer(),3)
	if not check(response!=null and session.bag.exchange({"circuitry":-1}),"capture valid perk quote then unrelated spend"):quit(1);return
	prior=receipt()
	denied=await read_line(response.next_id)
	if not check(denied!=null and "No rewire" in denied.text and receipt()==prior,"stale perk underfunded leaves remaining2"):quit(1);return
	if not reset_case(20,6,false):quit(1);return
	response=option(await offer(),6)
	session.progress.gain(100)
	if response==null or not session.progress.pick("junkyard_mechanic"):quit(1);return
	prior=receipt()
	denied=await read_line(response.next_id)
	if not check(denied!=null and receipt()==prior and not story.pilot_rewire_succeeded(),"stale quoted price cannot silently charge different amount after perk changes"):quit(1);return
	# Special settlement parameter cannot be used on another quest edge.
	if not reset_case(20,6,false):quit(1);return
	prior=receipt()
	if not check(not story.quests[Q].advance("pilot_clinic",session.bag,6) and receipt()==prior,"unrelated quest cannot use pilot-specific atomic parameter"):quit(1);return
	print("PILOT_REWIRE_ATOMIC_NATIVE_RESULT checks=",checks," failures=",failures," scope=actual_dialogue_story_inventory_historical_report_fixture")
	quit(1 if failures else 0)
