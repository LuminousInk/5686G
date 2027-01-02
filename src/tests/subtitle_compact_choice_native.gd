extends SceneTree
# Actual bundled font/compact choice solver, exact current Mara echo. No
# campaign or engine stage mutation; geometry/input mapping, not GPU pixels.
const Content=preload("res://content_path.gd")
const Subtitle=preload("res://first_watch/ui/subtitles.gd")
const Prefs=preload("res://first_watch/ui/preferences.gd")
const TalkPlan=preload("res://first_watch/play/conversation.gd")
const Roster=preload("res://first_watch/story/roster.gd")
var checks:=0
var failures:=0
var panel
var sent:Array[String]=[]
var old_text:int

func _initialize() -> void:run.call_deferred()
func check(ok:bool,label:String) -> bool:
	checks+=1;failures+=0 if ok else 1
	print("SUBTITLE_COMPACT ","PASS " if ok else "FAIL ",label)
	return ok

func at_size(wanted:Vector2i,echo:String,answers:Dictionary,expect_fallback:bool) -> bool:
	root.size=wanted
	for i in 6:await process_frame
	panel.speak("ticket",echo,"","bye",answers)
	for i in 4:await process_frame
	if not check(panel.compact_layout and panel.size==Vector2(wanted),"actual measured compact panel "+str(wanted)):return false
	var columns:=2 if panel.size.x<1100. and panel.size.y<500. and panel.size.x>panel.size.y and answers.size()>2 else 1
	var width:=minf(panel.size.x-28.,814.)
	var cell:float=(width-8.*(columns-1))/float(columns)
	var initial_px:int=[17,19,21][Prefs.options.text] if panel.size.x>panel.size.y and panel.size.y<380. else [19,21,23][Prefs.options.text]
	var minimum:float=48.+Prefs.options.text*5.
	var plan:Dictionary=panel._compact_choice_plan(cell,columns,initial_px,minimum)
	var heights:Array[float]=plan.heights
	var top:float=panel.size.y-21.-panel._choice_height(heights)
	var required_caption:float=panel._compact_caption_minimum()
	print("SUBTITLE_CHOICE_GEOMETRY window=",root.size," compact=",panel.size," rows=",heights," top=",top," caption_floor=",required_caption," fallback=",plan.fallback," answer_px=",plan.px)
	if not check(bool(plan.fallback)==expect_fallback and plan.px>=16 and plan.px<=initial_px and heights.size()==ceili(float(answers.size())/float(columns)),"expected compact fallback only when required "+str(wanted)):return false
	if not check(top>=required_caption+19. and top>=4.,"actual font minimum caption space and first answer on screen "+str(wanted)):return false
	var cx:float=panel.size.x*.5
	var y:=top
	var i:=0
	for row:int in heights.size():
		for col:int in columns:
			if i>=answers.size():break
			var id:String=answers.keys()[i]
			var r:=Rect2(cx-width*.5+col*(cell+8.),y,cell,heights[row])
			var lines:PackedStringArray=panel._wrapped(String(answers[id]),panel.BODY,plan.px,maxf(24.,cell-77.))
			if not check(Rect2(Vector2.ZERO,panel.size).encloses(r.grow(2.)) and lines.size()*plan.px*1.15+10.<=r.size.y+.01,"actual font choice fits "+id+" "+str(wanted)):return false
			i+=1
		y+=heights[row]+6.
	if not check(i==5 and panel.answers.keys()==answers.keys() and panel.words==echo,"all five actual response IDs and full caption preserved"):return false
	# Same native keypress path used by real subtitle input; no row is
	# renumbered by variable heights. Graphical/touch pixel evidence separate.
	sent.clear()
	var e:=InputEventKey.new()
	e.keycode=KEY_3
	e.physical_keycode=KEY_3
	e.pressed=true
	panel.handle(e)
	return check(sent==["plan"],"response number3 still same actual plan action")

func run() -> void:
	var scratch:=OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if not OS.has_feature("editor") or scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/") or FileAccess.file_exists(ConvoyState.SLOT):quit(2);return
	OS.set_environment("LONESTAR_TOUCH","1")
	old_text=Prefs.options.text;Prefs.options.text=2
	root.size=Vector2i(915,412)
	panel=Subtitle.new()
	root.add_child(panel)
	panel.command.connect(func(id:String):sent.append(id))
	var book:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Content.file("story/first_watch.json")))
	var echo:String=book.leads.ticket.echo
	var answers:Dictionary={"ask":book.leads.ticket.ask,
		"again":"Tell me about the "+Roster.CLAIMS.ticket[3].to_lower().trim_prefix("a ")+".",
		"plan":TalkPlan.plan_label("ticket","pilar"),
		"trade":"What do we have to trade?",
		"bye":"I’ll be back."}
	if not await at_size(Vector2i(915,412),echo,answers,false) or not await at_size(Vector2i(480,320),echo,answers,true):
		Prefs.options.text=old_text;quit(1);return
	Prefs.options.text=old_text
	print("SUBTITLE_COMPACT_NATIVE_RESULT checks=",checks," failures=",failures," scope=actual_font_geometry_not_pixels")
	quit(1 if failures else 0)
