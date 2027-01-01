extends SceneTree
# Detached public-safe actual HUD.bearing + Wayfinding.update contract.
# Synthetic positions and record only, no world, user save, private assets,
# forced live story or device/pixel claim. Ordinary replay is separate.
const HUD = preload("res://gameplay/hud.gd")
const MapGuide = preload("res://first_watch/ui/wayfinding.gd")
const Prefs = preload("res://first_watch/ui/preferences.gd")

class PlaceProbe extends RefCounted:
	var global_position:=Vector3.ZERO
	var driving:=false

class RaidProbe extends RefCounted:
	var active:=false

class YardProbe extends RefCounted:
	var defense:=RaidProbe.new()

class DirectorProbe extends RefCounted:
	var fighting:=false

class StoryProbe extends RefCounted:
	var tracked: String="act1_timetable"
	var live:=true
	var points: Array=[Vector3(-4,0,0)]
	func trackable(id:String)->bool:
		return id==tracked and live
	func goals()->Array:
		return points.duplicate()

class WatchProbe extends RefCounted:
	var game
	func destination()->Vector3:
		return Vector3(4,0,0)

class GameProbe extends RefCounted:
	var player:=PlaceProbe.new()
	var car:=PlaceProbe.new()
	var yard:=YardProbe.new()
	var director:=DirectorProbe.new()
	var story:=StoryProbe.new()
	var convoy:=ConvoyState.new()
	var watch:=WatchProbe.new()
	var hud
	func focus()->String:
		return ""

var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
	if ok:
		passed+=1
	else:
		failed+=1
	print("INEZ_AUTO_EXPEDITION_PRIORITY ","PASS " if ok else "FAIL ",label)

func same(actual,expected:float)->bool:
	return actual!=null and absf(wrapf(float(actual)-expected,-PI,PI))<.002

func _initialize()->void:
	call_deferred("run")

func run()->void:
	var original_guidance:int=int(Prefs.options.guidance)
	Prefs.options.guidance=1
	var game:=GameProbe.new()
	game.hud=HUD.new()
	game.watch.game=game
	var overlay=MapGuide.new()
	overlay.w=game.watch
	var record:=game.convoy
	record.profile=ConvoyState.DEFAULT.duplicate()
	record.day=2
	record.heard=["lyle"]
	record.route="lyle"
	record.fixed=["randy","truck"]
	var route_bearing:=PI*.5
	var story_bearing:=-PI*.5
	overlay.update(.016)
	check(overlay.pin=="lyle" and overlay.position_3d==game.watch.destination(),"ordinary automatic expedition on foot for main goal")
	game.car.driving=true
	check(same(game.hud.bearing(game),route_bearing),"ordinary automatic mounted expedition for main goal")
	game.story.tracked="act1_inez_radio"
	var before:=record.snapshot()
	game.car.driving=false
	overlay.update(.016)
	check(overlay.pin=="" and not overlay.position_3d.is_finite() and same(game.hud.bearing(game),story_bearing),"automatic on-foot expedition does not override live resolved side")
	game.car.driving=true
	check(same(game.hud.bearing(game),story_bearing),"automatic mounted expedition yields to live resolved side")
	check(record.snapshot()==before and game.story.tracked=="act1_inez_radio","side presentation never changes chosen route or trackers")
	record.tracked="lyle"
	game.car.driving=false
	overlay.update(.016)
	check(overlay.pin=="lyle" and overlay.position_3d==game.watch.destination(),"explicit TX77 selected route keeps on-foot marker")
	game.car.driving=true
	check(same(game.hud.bearing(game),route_bearing),"explicit TX77 selected route keeps mounted compass")
	record.tracked=""
	game.story.live=false
	game.car.driving=false
	overlay.update(.016)
	check(overlay.pin=="lyle","inactive tracked side returns automatic marker")
	game.car.driving=true
	check(same(game.hud.bearing(game),route_bearing),"inactive tracked side returns mounted route")
	game.story.live=true
	game.story.points=[]
	game.car.driving=false
	overlay.update(.016)
	check(overlay.pin=="lyle","unresolved side with no goal returns automatic marker")
	game.car.driving=true
	check(same(game.hud.bearing(game),route_bearing),"unresolved side with no goal returns mounted route")
	game.story.points=[Vector3.INF]
	game.car.driving=false
	overlay.update(.016)
	check(overlay.pin=="lyle","nonfinite side goal cannot suppress automatic marker")
	game.car.driving=true
	check(same(game.hud.bearing(game),route_bearing),"nonfinite side goal cannot suppress mounted route")
	game.story.points=[Vector3(-4,0,0)]
	Prefs.options.guidance=0
	game.car.driving=false
	overlay.update(.016)
	check(overlay.pin=="" and not overlay.position_3d.is_finite(),"guidance off preserves existing hidden auto marker")
	game.car.driving=true
	check(same(game.hud.bearing(game),story_bearing),"guidance off leaves ordinary story compass")
	Prefs.options.guidance=1
	record.tracked="lyle"
	game.story.tracked="act1_timetable"
	game.story.points=[Vector3(0,0,-5)]
	game.yard.defense.active=true
	game.director.fighting=true
	game.car.driving=false
	overlay.update(.016)
	check(overlay.pin=="lyle","existing explicit on-foot marker during raid remains unchanged")
	game.car.driving=true
	check(same(game.hud.bearing(game),0.),"active raid retains ordinary main story bearing over manual route")
	check(record.route=="lyle" and record.tracked=="lyle" and game.story.tracked=="act1_timetable","raid control never mutates either tracker")
	Prefs.options.guidance=original_guidance
	overlay.w=null
	game.watch.game=null
	overlay.free()
	game.hud.art.free()
	game.hud.screen.free()
	game.hud.free()
	game.hud=null
	print("INEZ_AUTO_EXPEDITION_PRIORITY RESULT passed=",passed," failed=",failed)
	quit(0 if failed==0 else 1)
