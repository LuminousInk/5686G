class_name Director
extends Node

# Runs the act: the opening, the raids, the voice on the loudspeakers, the road north and the end.
const RAIDS := {"first_bell":"raid_640","second_bell":"raid_915","hold":"raid_410","send":"raid_410","talk":"raid_410"}
var game
var words := {}
var acting := false
var label := ""
var fighting := false
var clock := 0.0
var cues := []
var built := false
var opening_armed := false
var raid_generation := 0
var sites: Sites
var hours: Hours
var opening: Opening


func _init(session) -> void:
	game = session
	name = "Director"
	words = game.data("story/pages")


func _ready() -> void:
	sites = Sites.new(game)
	add_child(sites)
	hours = Hours.new(game)
	add_child(hours)
	opening = Opening.new(game)
	add_child(opening)
	game.story.fired.connect(heard)
	game.story.moved.connect(moved)


# A new game, from the first page.
func begin() -> void:
	acting = true
	if game.watch!=null:
		return # First Watch owns the medical/manifest opening.
	if game.story.order or game.story.has("old_save"):
		return
	game.news.show_pages(words.opening,opened)


func opened() -> void:
	game.player.rotation.y = PI+atan2(1.,42.) if game.get_parent().get_meta("campaign_opening",false) else PI
	game.story.advertise("act1_timetable")
	later(1.2,func(): speak("Loudspeaker","siren"))
	if hosted_opening():
		opening_armed = true
	else:
		later(5.0,func(): insist("raid_prologue"))


# The hosted campaign starts when the leader reaches the actual gate objective,
# not while learning controls. No new flag, quest, reward, countdown or input.
func hosted_opening() -> bool:
	return bool(game.get_parent().get_meta("campaign_opening",false))


func opening_ready() -> bool:
	if game.watch!=null:
		return false # Do not arm the ordinary gate prologue underneath the camp.
	if not opening_armed or not acting or not game.story.at("act1_timetable","wake"):
		return false
	if game.hp<=0 or game.yard.defense.active or game.car.driving or game.modal or game.news.reading() or game.yard.selected>=0 or not game.player.is_on_floor():
		return false
	var marker = game.story.locate("gate")
	if not marker is Vector3:
		return false
	var here: Vector3 = game.player.global_position
	return Vector2(here.x-marker.x,here.z-marker.z).length()<=10.0


func later(wait: float, what: Callable) -> void:
	cues.append([clock+wait,what])


# Lines the loudspeakers say, picked by what the player has done.
func speak(who: String, set_name: String, gap := .4) -> void:
	for row in words.speaker.get(set_name,[]):
		if row.get("if",[]).all(game.story.has) and not row.get("unless",[]).any(game.story.has):
			var line := func(): game.news.say(row.get("who",who),row.say,gap,row.get("unless",[]))
			# A delayed line belongs only to the same active raid, never a retry or later raid.
			if row.has("wait"):
				var generation := raid_generation
				var raid_label := label
				later(row.wait,func():
					if fighting and game.yard.defense.active and raid_generation==generation and label==raid_label and not opening.in_sight() and row.get("if",[]).all(game.story.has) and not row.get("unless",[]).any(game.story.has):
						line.call())
			else:
				line.call()


# The first-night defence is an explicit player decision after commissioning
# and choosing a lead. It does not advance the camp clock or lock the route.
func first_watch_defense_due() -> bool:
	return game.watch!=null and game.convoy.active() and game.convoy.day==1 and game.story.has("heard_brief") and game.convoy.route in ConvoyState.CREW and game.story.at("act1_timetable","wake") and not game.story.has("raid_prologue")


func first_watch_defense_ready() -> bool:
	if not first_watch_defense_due() or not acting or fighting or game.yard.defense.active or game.hp<=0:
		return false
	return Thumbs.in_yard(game) and not game.car.driving and not game.watch.busy() and not game.watch.legacy() and not game.watch.host.menu.opened and not game.watch.host.mail.mail_open and game.player.is_on_floor() and game.rounds>0


func due() -> String:
	if game.watch!=null and game.convoy.day==1:
		return "raid_prologue" if first_watch_defense_due() else ""
	if game.watch!=null and game.convoy.active() and game.convoy.day>1 and game.story.at("act1_timetable","wake"):
		return "raid_prologue"
	return RAIDS.get(game.story.quests["act1_timetable"].stage,"")


# The yard bell. It brings on whatever is due next.
func ring() -> bool:
	if game.yard.defense.active or game.hp<=0:
		return false
	if game.watch!=null and game.convoy.day==1:
		if not first_watch_defense_ready():
			game.notify("Choose a lead and be ready in the yard before ringing the bell.")
			return false
		return raid("raid_prologue")
	if not Thumbs.in_yard(game):
		game.notify("Go back to the yard first")
		return false
	var next := due()
	if next.is_empty():
		if game.story.has("act1_complete"):
			# First the stragglers, then the yard's own raids, which grow for as long as anyone wants them.
			if not game.story.has("raid_after"):
				return raid("raid_after")
			return raid("raid_endless")
		game.notify("Nothing is due yet")
		return false
	if next=="raid_410" and game.story.at("act1_timetable","send") and not game.story.has("governor_fitted"):
		game.notify("Prepare the tanker departure interlock first")
		return false
	if game.story.at("act1_timetable","talk") and not game.story.has("wendell_relieved"):
		# He comes in alone, and waits to be spoken to.
		if game.story.mark("parley"):
			speak("Quartermaster","parley")
		else:
			game.notify("He is waiting at the front gate")
		return true
	return raid(next)


func heard(event: String) -> void:
	if event=="wendell_relieved":
		game.story.mark("plan_talking")
		later(4,func(): insist("raid_410"))
	elif event=="quest:triage_accept":
		game.story.mark("triage_open")


func ready_to_ring() -> bool:
	if game.watch!=null and game.convoy.day==1:
		return first_watch_defense_ready()
	return Thumbs.in_yard(game) and (not due().is_empty() or game.story.has("act1_complete"))


# Dead, and up again on the turntable. Nothing that was won is lost; the same fight is still owed.
func again() -> void:
	fighting = false
	label = ""
	cues.clear()
	sites.clear()
	if game.watch!=null:
		if due():
			game.notify("Ring the bell to try again")
		return
	if game.story.at("act1_timetable","wake"):
		if hosted_opening():
			opening_armed = true
		else:
			later(2.5,func(): insist("raid_prologue"))
	elif due():
		game.notify("Ring the bell to try again")


func raid(id: String) -> bool:
	var plan: Dictionary = words.raids.get(id,{})
	var groups: Array = plan.get("groups",[])
	var lanes: Array = plan.get("lanes",[])
	for turn in plan.get("turns",[]):
		if turn.get("if",[]).all(game.story.has) and (not turn.has("at") or game.story.at(turn.at[0],turn.at[1])):
			groups = turn.get("groups",groups)
			lanes = turn.get("lanes",lanes)
			break
	var defense = game.yard.defense
	if groups.is_empty():
		groups = defense.waves[mini(defense.completed+2,defense.waves.size()-1)].groups
	var ok: bool = defense.start_custom(groups,lanes,id,id=="raid_endless" and defense.completed<defense.waves.size())
	if not ok:
		return false
	label = id
	raid_generation += 1
	if id=="raid_prologue": opening_armed = false
	fighting = true
	game.notify(plan.get("title","They are back"))
	game.news.hush()
	speak("The Tallyman",id)
	game.story.fired.emit("bell")
	return true


# The way in may still be being measured just after a load. A raid that is owed keeps asking until it starts.
func insist(id: String) -> void:
	if not game.yard.defense.active and game.hp>0 and not raid(id):
		later(.5,func(): insist(id))

func over() -> void:
	var id := label
	label = ""
	if id.is_empty():
		return
	# Whatever was shouted during the fight is old news now.
	game.news.hush()
	# Supplies first, so the news of what comes next is the last thing on the glass.
	var before_level: int = game.progress.level()
	var first_completion: bool = not game.story.has(id)
	var gun := GunShelf.story_news(game,id)
	speak("Loudspeaker",id+"_after")
	if id=="raid_640" and first_completion:
		opening.aftermath()
	if id=="raid_410":
		later(3.5,finale)
	else:
		game.story.fire(id)
	if game.front:
		var load_up: Dictionary = Front.SUPPLIES.duplicate()
		if game.story.has("freight_priority_promised") or game.story.has("both_promised"):
			load_up.metal_scrap = 12
		load_up = game.bag.take(load_up)
		var heading := "Supplies in" if load_up else "Bag full"
		# The ordinary reward receipt replaces the earlier level notice. Keep
		# the mobile guidance on that same receipt, with no extra notice or reward.
		if Front.touch and id=="raid_prologue" and game.progress.level()>before_level and game.progress.points()>0:
			heading += " · Level %d: PAD > Perks" % game.progress.level()
		var receipt := heading+"   ·   "+"   ".join(load_up.keys().map(func(id): return "+%d %s" % [load_up[id],PadPages.label(id)]))+gun
		game.notify(receipt)
		# The camp overlay returns as the Day 1 fight ends. Present the same
		# real paid reward through its existing toast instead of losing it.
		if id=="raid_prologue" and first_completion and game.watch!=null and game.convoy.active() and game.convoy.day==1 and game.story.has(id):
			game.watch.notice("Gate clear   /   "+receipt)
		game.saves.checkpoint()
	elif not gun.is_empty():
		game.notify(gun.trim_prefix("   ·   "))
	if game.watch!=null and game.convoy.active() and not game.front:
		if id=="raid_prologue" and first_completion and game.convoy.day==1 and game.story.has(id):
			game.watch.notice("Gate clear   /   "+(gun.trim_prefix("   ·   ") if gun else "Watch complete"))
		game.saves.checkpoint()


func finale() -> void:
	var how: String = {"hold":"held","send":"sent","talk":"relieved"}.get(game.story.quests["act1_timetable"].stage,"held")
	game.story.fire("raid_410")
	# The win counts from here. Until the last page is turned, a load still owes the player the ending.
	game.story.mark("ending_unread")
	if game.front or (game.watch!=null and game.convoy.active()):
		game.saves.checkpoint()
	if how=="sent":
		await Departure.begin(game).gone
		sync_tanker()
	ending()


func ending() -> void:
	var pages := []
	for row in words.ending:
		if row.get("if",[]).all(game.story.has) and not row.get("unless",[]).any(game.story.has):
			pages.append(row)
	game.news.show_pages(pages,func():
		game.story.marks.erase("ending_unread")
		game.saves.checkpoint()
		game.notify("Act One complete   ·   The yard is yours. Ring the bell when you want a fight"))


# The tanker is the only departing fixture. Story flags control its availability.
# No. 6 remains the stationary Boneyard reactor on every ending and load.
func sync_tanker() -> void:
	if game.fixtures:
		game.fixtures.refresh()


func moved(quest: String, stage: String) -> void:
	if quest=="act1_timetable":
		speak("Loudspeaker","at_"+stage)


func _physics_process(delta: float) -> void:
	clock += delta
	if opening_ready():
		opening_armed = false
		insist("raid_prologue")
	for cue in cues.duplicate():
		if clock>=cue[0]:
			cues.erase(cue)
			cue[1].call()
	var defense = game.yard.defense
	if fighting and not defense.active:
		fighting = false
		if game.hp>0 and defense.attackers.is_empty():
			over()
		else:
			label = ""
	# Doc Vance said she would come out once. She does.
	if fighting and label=="raid_410" and game.hp>0 and game.hp<30 and game.story.has("vance_stands") and game.story.mark("vance_came"):
		game.hp = mini(game.progress.max_hp(),game.hp+60)
		game.news.say("Vance","Got you. Hold still. All right, stop holding still.")
	if Engine.get_physics_frames()%90==0:
		notice()
	if not built and game.story.built():
		built = true
	if built and game.story.at("act1_timetable","build"):
		game.story.fire("built")
	if game.story.built() and game.story.at("side_neighbors","locked") and game.story.has("raid_640"):
		game.story.fire("envoy_here")


# People talk about what goes up.
func notice() -> void:
	for site in game.plots.sites:
		if site.building:
			game.story.mark("built_"+site.building)


# What is still owed when a save is loaded.
func resume() -> void:
	acting = game.front!=null or (game.watch!=null and game.convoy.active())
	cues.clear()
	label = ""
	fighting = false
	built = false
	sites.clear()
	sync_tanker()
	opening_armed = false
	if acting and game.watch==null and game.story.at("act1_timetable","wake"):
		if hosted_opening():
			opening_armed = true
		else:
			later(2,func(): insist("raid_prologue"))
	elif game.story.has("ending_unread"):
		later(1.5,ending)
