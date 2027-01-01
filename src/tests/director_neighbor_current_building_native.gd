extends SceneTree
# Detached public source regression: actual Director tick, actual StoryWords
# built() and actual QuestEngine edge/cap/reputation. Synthetic plot snapshots
# mirror the build/demolish assignments; no world/raid/physical input claim.
const Content=preload("res://content_path.gd")

class PlotProbe extends RefCounted:
	var sites: Array=[{"building":""}]
	var catalog: Dictionary={}

class DefenseProbe extends RefCounted:
	var active:=false
	var attackers: Array=[]

class YardProbe extends RefCounted:
	var defense:=DefenseProbe.new()

class StoryProbe extends StoryWords:
	var engine:=QuestEngine.new()
	var inventory:=InventoryState.new()
	var events: Array=[]
	var envoy_eligible:=false
	func at(quest:String,stage:String)->bool:
		return quest=="side_neighbors" and engine.stage==stage
	func fire(event:String)->void:
		events.append(event)
		if event=="envoy_here":
			# Existing People.refresh responds to fired and derives faction
			# residency from current StoryWords.built(faction).
			envoy_eligible=built("yard")
			engine.advance("near_arrive",inventory)

class GameProbe extends RefCounted:
	var watch:=RefCounted.new()
	var yard:=YardProbe.new()
	var plots:=PlotProbe.new()
	var story:=StoryProbe.new()
	func _init(spec:Dictionary,catalog:Dictionary)->void:
		plots.catalog=catalog
		story.game=self
		story.engine.setup(spec)
		story.inventory.setup([{"id":"caps","max_stack":100}],{})
	func data(_id:String)->Dictionary:
		return {}

var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
	if ok:
		passed+=1
	else:
		failed+=1
	print("NEIGHBOR_CURRENT_BUILDING ","PASS " if ok else "FAIL ",label)

func _initialize()->void:
	call_deferred("run")

func run()->void:
	var quest_doc: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Content.file("story/quests.json")))
	var plot_doc: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Content.file("buildings/plots.json")))
	var spec: Dictionary={}
	for q in quest_doc.quests:
		if q.id=="side_neighbors":spec=q
	var catalog: Dictionary={}
	for b in plot_doc.buildings:
		if b.id in ["repair_shop","battlement"]:catalog[b.id]=b
	if spec.is_empty() or catalog.size()!=2:
		check(false,"actual authored quest/building fixtures missing")
		quit(1)
		return
	var game:=GameProbe.new(spec,catalog)
	var story:=game.story
	var director:=Director.new(game)
	director._physics_process(.016)
	check(not director.built and story.engine.stage=="locked" and story.events.is_empty(),"no current or historical building")
	# Exact authored yard non-wall building and regular Plot.build assignment.
	game.plots.sites[0].building="repair_shop"
	director._physics_process(.016)
	check(director.built and story.built("yard") and story.events.is_empty(),"actual current faction building before raid does not offer quest")
	# Exact Plots.demolish clears building (detached test snapshot).
	game.plots.sites[0].building=""
	check(director.built and not story.built() and not story.built("yard"),"historical main latch remains but current envoy building absent")
	story.mark("raid_640")
	director._physics_process(.016)
	check(story.engine.stage=="locked" and story.events.is_empty() and not story.envoy_eligible,"after demolition completed raid cannot create ghost envoy quest")
	check(story.inventory.count("caps")==0 and story.engine.history.is_empty(),"no phantom start or reward")
	# Independent wall-only negative control; no synthetic historical latch.
	var walls:=GameProbe.new(spec,catalog)
	var other:=walls.story
	var next:=Director.new(walls)
	walls.plots.sites[0].building="battlement"
	other.mark("raid_640")
	next._physics_process(.016)
	check(not other.built() and other.engine.stage=="locked" and other.events.is_empty(),"wall-only build cannot create faction envoy")
	# Actual same-instance rebuild after the source-level demolished/raid sequence.
	game.plots.sites[0].building="repair_shop"
	director._physics_process(.016)
	check(story.built("yard") and story.envoy_eligible and story.events==["envoy_here"] and story.engine.stage=="owed","current rebuilt faction starts actual authored quest and envoy is now eligible")
	director._physics_process(.016)
	check(story.events==["envoy_here"] and story.engine.history==["near_arrive"] and story.inventory.count("caps")==0,"repeated tick never repeats quest start or gives reward")
	check(story.engine.advance("near_keep",story.inventory) and story.inventory.count("caps")==30 and int(story.engine.reputation.get("roundhouse",0))==2,"existing authored envoy reward and reputation once")
	check(not story.engine.advance("near_keep",story.inventory) and story.inventory.count("caps")==30,"existing quest engine cannot repeat reward")
	director._physics_process(.016)
	check(story.events==["envoy_here"] and story.engine.stage=="kept","completed quest never reopens on current building")
	director.free()
	next.free()
	story.free()
	other.free()
	print("NEIGHBOR_CURRENT_BUILDING RESULT passed=",passed," failed=",failed)
	quit(0 if failed==0 else 1)
