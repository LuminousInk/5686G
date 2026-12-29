extends RefCounted

# Irreversible touch choices keep one physical owner. Existing keyboard,
# mouse and all other touch actions still use Thumbs' original dispatch.
var finger := -1
var picked:Dictionary={}
var valid := false

func reset()->void:
	finger=-1
	picked.clear()
	valid=false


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
			if not found.is_empty() or spot.get("key","") not in ["F5","F9"]:return {}
			found={"kind":"pause","key":spot.key,"rect":spot.rect,"size":screen.size}
		return found
	elif t.mode in ["walk","map"] and not t.game.yard.defense.active and t.game.director.ready_to_ring():
		t.lay()
		for item in t.pads:
			if at.distance_to(item.at)<=item.r*1.18:
				if item.id=="V" and item.text=="BELL":
					return {"kind":"bell","mode":t.mode,"size":t.size,"due":t.game.director.due(),"at":item.at,"r":item.r}
				return {}
	return {}


func advance(t,event:InputEvent)->bool:
	var death:bool=t.mode=="front" and t.front.state=="dead"
	if event is InputEventScreenDrag:
		if event.index==finger:
			if target(t,event.position)!=picked:valid=false
			return true
		return death
	if not event is InputEventScreenTouch:return false
	if event.pressed and not event.canceled:
		var found:=target(t,event.position)
		if found.is_empty():return death
		if finger<0 and not t.held.has(event.index) and event.index!=t.stick and event.index!=t.gaze:
			finger=event.index;picked=found;valid=true
			if picked.kind=="bell":t.held[finger]="V"
		return true
	if event.index!=finger:return death
	var commit:bool=valid and not event.canceled and target(t,event.position)==picked
	var choice:Dictionary=picked.duplicate()
	if choice.kind=="bell":t.held.erase(finger)
	reset()
	if commit:
		match choice.kind:
			"bell":t.key(KEY_V)
			"death":t.key(int(choice.key))
			"pause":t.click(event.position)
	return true
