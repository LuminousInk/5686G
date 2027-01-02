extends SceneTree
# Focused actual DialogueManager + StoryWords + InventoryState contract.
# Isolated Session stands in for the game shell, never an owner campaign.
# Test deliberate repeat purchases, capacity and stale response predicates.
const Content = preload("res://content_path.gd")

class Session:
	extends RefCounted
	var bag := InventoryState.new()
	var progress := ProgressionState.new()
	var notices: Array[String]=[]
	func data(id:String) -> Dictionary:
		return JSON.parse_string(FileAccess.get_file_as_string(Content.file(id+".json")))
	func notify(message:String) -> void:
		notices.append(message)

var checks:=0
var failures:=0
var session:Session
var story:Story
var book:DialogueResource

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,label:String) -> bool:
	checks+=1
	failures+=0 if ok else 1
	print("MABEL_ATOMIC ","PASS " if ok else "FAIL ",label)
	return ok

func reset_stock(caps:int,food:int,extra_capacity:int=0) -> bool:
	session.bag=InventoryState.new()
	session.bag.capacity=extra_capacity
	session.notices.clear()
	var rows:Array=session.data("items/consumables_loot").items
	var stock:Dictionary={}
	if caps>0:stock.caps=caps
	if food>0:stock.food=food
	return session.bag.setup(rows,stock)

func read_line(id:String) -> Variant:
	if id.is_empty():return null
	var result=await book.get_next_dialogue_line(id,[{"story":story}])
	for record in book.lines.values():
		record.erase("resource")
	return result

func buy_response(line) -> DialogueResponse:
	if line:
		for response in line.responses:
			if response.is_allowed and response.text=="Four caps.":return response
	return null

func offer() -> DialogueResponse:
	var line=await read_line("good")
	return buy_response(line)

func exact_stock(caps:int,food:int) -> bool:
	return session.bag.count("caps")==caps and session.bag.count("food")==food and session.bag.stock.size()==int(caps>0)+int(food>0)

func run() -> void:
	var scratch:=OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if not OS.has_feature("editor") or scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/") or FileAccess.file_exists(ConvoyState.SLOT):
		quit(2);return
	session=Session.new()
	story=Story.new(session)
	root.add_child(story)
	book=Engine.get_singleton("DialogueManager").create_resource_from_text(FileAccess.get_file_as_string(Content.file("story/talk/mabel.dialogue")))
	if not check(book!=null and not book.lines.is_empty(),"actual dialogue book compiles"):quit(1);return
	# Fresh real item catalog. Extra capacity is part of actual InventoryState.
	if not check(reset_stock(4,1003,5) and session.bag.limit("food")==1004,"real food catalog plus capacity"):
		quit(1);return
	var response=await offer()
	if not check(response!=null and exact_stock(4,1003) and session.notices.is_empty(),"read-only offer has no transaction"):
		quit(1);return
	var bought=await read_line(response.next_id)
	if not check(bought!=null and "best thing" in bought.text and exact_stock(0,1004) and story.mabel_purchase_succeeded() and session.notices.size()==1,"one actual native response atomically buys exact last available food"):
		quit(1);return
	await read_line(bought.next_id)
	if not check(exact_stock(0,1004) and session.notices.size()==1,"continuing success dialogue cannot charge again"):
		quit(1);return
	if not reset_stock(20,999):quit(1);return
	var full=await read_line("good")
	if not check(full!=null and "pack's full" in full.text and buy_response(full)==null and exact_stock(20,999) and session.notices.is_empty(),"full food hides sale and leaves caps unchanged"):
		quit(1);return
	if not reset_stock(3,0):quit(1);return
	var poor=await read_line("good")
	if not check(buy_response(poor)==null and exact_stock(3,0) and session.notices.is_empty(),"insufficient caps hides sale and gives no free food"):
		quit(1);return
	# Simulate a legitimate unrelated inventory change after seeing an offer,
	# then apply the exact stale native response via its compiled next_id.
	if not reset_stock(8,998):quit(1);return
	response=await offer()
	if not check(response!=null and session.bag.exchange({"food":1}),"capture offer then fill stack"):quit(1);return
	var denied=await read_line(response.next_id)
	if not check(denied!=null and "No sale" in denied.text and exact_stock(8,999) and not story.mabel_purchase_succeeded() and session.notices.size()==1,"stale capacity refusal neither debits nor falsely promises meal"):
		quit(1);return
	if not reset_stock(4,0):quit(1);return
	response=await offer()
	if not check(response!=null and session.bag.exchange({"caps":-4}),"capture offer then spend funds elsewhere"):quit(1);return
	denied=await read_line(response.next_id)
	if not check(denied!=null and "No sale" in denied.text and exact_stock(0,0) and not story.mabel_purchase_succeeded() and session.notices.size()==1,"stale caps refusal never credits food"):
		quit(1);return
	if not reset_stock(8,0):quit(1);return
	response=await offer()
	var second_preview=await offer()
	if not check(response!=null and second_preview!=null and exact_stock(8,0) and session.notices.is_empty(),"repeated quote reads cannot buy"):
		quit(1);return
	bought=await read_line(response.next_id)
	if not check(bought!=null and exact_stock(4,1) and session.notices.size()==1,"first deliberate native choice once"):quit(1);return
	await read_line(bought.next_id)
	response=await offer()
	if not check(response!=null and exact_stock(4,1),"second deliberately reopened offer available"):quit(1);return
	bought=await read_line(response.next_id)
	await read_line(bought.next_id)
	if not check(exact_stock(0,2) and session.notices.size()==2 and story.order.is_empty() and story.flags.is_empty() and story.marks.is_empty(),"exactly two separate purchases, no extra flags or quest changes"):
		quit(1);return
	print("MABEL_ATOMIC_NATIVE_RESULT checks=",checks," failures=",failures," scope=actual_dialogue_inventory_not_physical_town")
	quit(1 if failures else 0)
