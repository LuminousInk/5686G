extends RefCounted
const Posts = preload("res://first_watch/story/posts.gd")

# Irreversible touch choices keep one physical owner. Existing keyboard,
# mouse and all other touch actions still use Thumbs' original dispatch.
var finger := -1
var picked:Dictionary={}
var valid := false

func reset()->void:
	finger=-1
	picked.clear()
	valid=false


# Night Mail belongs to the travel host and its boxes are not in Interact.
static func mail(t):
	return t.game.get_parent().get_parent().get("mail") if t.front.hosted_ui else null


static func reading(t)->bool:
	var post=mail(t)
	return post!=null and post.mail_open


static func read(t)->bool:
	var post=mail(t)
	return post!=null and post.read_mail()


static func find_enabled(t)->bool:
	if t.mode!="walk" or not is_instance_valid(t.game.watch) or not t.game.convoy.active() or t.game.watch.legacy() or t.game.yard.defense.active or not t.game.is_inside_tree():
		return false
	# Resolve the actual autoload at runtime; --script compilation may occur
	# before its global identifier exists. An absent console cannot be open.
	var console:Node=t.game.get_node_or_null("/root/LimboConsole")
	if not is_instance_valid(console):
		return true
	if not console.has_method("is_open"):
		return false
	var open:Variant=console.call("is_open")
	return open is bool and not open


static func active_find(t)->String:
	if not find_enabled(t):return ""
	# The existing walk layout already queries the real visible interaction.
	# Match its exact original, unique FINDS action without another world ray.
	for id: String in Posts.FINDS:
		if t.game.watch.camp.usable(id) and t.walk_focus==Posts.action(id,true):
			return id
	return ""


static func walk_target(t,at:Vector2)->Dictionary:
	var find_id:=active_find(t)
	var bell:bool=not t.game.yard.defense.active and t.game.director.ready_to_ring()
	for item in t.pads:
		if at.distance_to(item.at)<=item.r*1.18:
			if item.id=="E" and not find_id.is_empty():
				return {"kind":"salvage","mode":t.mode,"size":t.size,"find":find_id,"at":item.at,"r":item.r}
			if bell and item.id=="V" and item.text=="BELL":
				return {"kind":"bell","mode":t.mode,"size":t.size,"due":t.game.director.due(),"at":item.at,"r":item.r}
			return {}
	return {}


static func target(t,at:Vector2)->Dictionary:
	if not at.is_finite() or t.current()!=t.mode:return {}
	if t.mode=="front" and t.front.state=="dead":
		var local:Vector2=t.front.get_global_transform_with_canvas().affine_inverse()*at
		for spot in t.front.spots:
			if spot.key in [KEY_ENTER,KEY_Q] and spot.rect.has_point(local):
				return {"kind":"death","key":spot.key,"rect":spot.rect,"size":t.front.size}
	elif t.mode=="pause":
		var screen:PadScreen=t.game.hud.screen
		if screen.current()!="pause" or screen.kind!="pause":return {}
		var found:Dictionary={}
		for spot in screen.spots:
			if not spot.rect.has_point(at):continue
			# Quit can discard unsaved progress. Require the same owner and
			# matching release as Save and Load before dispatching the click.
			if not found.is_empty() or spot.get("key","") not in ["F5","F9","Q"]:return {}
			found={"kind":"pause","key":spot.key,"rect":spot.rect,"size":screen.size}
		return found
	elif t.mode in ["walk","map"] and (find_enabled(t) or (not t.game.yard.defense.active and t.game.director.ready_to_ring())):
		t.lay()
		return walk_target(t,at)
	return {}


func validate(t)->void:
	# The caller has just rebuilt the same visible layout, with no extra ray.
	if valid and picked.get("kind","")=="salvage" and (t.current()!=t.mode or walk_target(t,picked.at)!=picked):
		valid=false


func advance(t,event:InputEvent)->bool:
	var death:bool=t.mode=="front" and t.front.state=="dead"
	if event is InputEventScreenDrag:
		if event.index==finger:
			if target(t,event.position)!=picked:valid=false
			return true
		return death
	if not event is InputEventScreenTouch:return false
	if event.pressed and not event.canceled:
		if event.index==finger and picked.get("kind","")=="salvage":
			if target(t,event.position)!=picked:valid=false
			return true
		var found:=target(t,event.position)
		if found.is_empty():return death
		if finger<0 and not t.held.has(event.index) and event.index!=t.stick and event.index!=t.gaze:
			finger=event.index;picked=found;valid=true
			if picked.kind=="bell":t.held[finger]="V"
			if picked.kind=="salvage":t.held[finger]="E"
		return true
	if event.index!=finger:return death
	var commit:bool=valid and not event.canceled and target(t,event.position)==picked
	var choice:Dictionary=picked.duplicate()
	if choice.kind in ["bell","salvage"]:t.held.erase(finger)
	reset()
	if commit:
		match choice.kind:
			"bell":t.key(KEY_V)
			"salvage":t.key(KEY_E)
			"death":t.key(int(choice.key))
			"pause":t.click(event.position)
	return true
