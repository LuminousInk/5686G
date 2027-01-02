extends "res://tests/first_watch_inez.gd"
# Real signed ordinary Mara talk after actual opening/crew/dawn. No artificial
# modal, direct dialogue choice, story mutation, or player teleport. Landscape
# phone-sized UI and actual InputEventScreenTouch/Drag through root input.
var mode:=OS.get_environment("LONESTAR_TALK_TOUCH_MODE")
var expected_negative:=false

func frames(n:int=6)->void:
	for i in n:await process_frame

func touch(index:int,at:Vector2,down:bool,canceled:bool=false)->void:
	var e:=InputEventScreenTouch.new()
	e.index=index;e.position=at;e.pressed=down;e.canceled=canceled
	root.push_input(e,true)

func drag(index:int,from:Vector2,to:Vector2)->void:
	var e:=InputEventScreenDrag.new()
	e.index=index;e.position=to;e.relative=to-from
	root.push_input(e,true)

func choose_rect(words:String)->Rect2:
	await frames(4)
	var screen:PadScreen=game.hud.screen
	for i in 180:
		var rows:Array=Talk.options(game)
		if game.conversation.active and screen.kind=="talk" and screen.hush<=0. and screen.parting<=0. and screen.spots.size()==rows.size() and not rows.is_empty():
			for j in rows.size():
				if words not in rows[j]:continue
				for spot:Dictionary in screen.spots:
					if spot.row==j:
						return screen.get_global_transform_with_canvas()*spot.rect
		await process_frame
	return Rect2()

func stable()->Dictionary:
	return {"modal":game.modal,"replies":game.conversation.replies.duplicate(),"generation":game.conversation.generation,"active":game.conversation.active,"story":game.story.snapshot(),"stock":game.bag.stock.duplicate(true),"progress":game.progress.snapshot(),"convoy":game.convoy.snapshot()}

func mark_set()->bool:
	return game.story.has("inez_gate") or game.story.has("inez_clinic")

func open_hub(already_open:bool=false)->bool:
	if not already_open and not await visit("ticket"):return false
	for i in 8:
		if game.conversation.active and not Talk.options(game).is_empty():break
		await tap(KEY_1)
	return check(game.conversation.active and game.conversation.who=="ticket" and not Talk.options(game).is_empty(),"actual ordinary Mara conversation after dawn")

func bounds(rect:Rect2)->bool:
	return rect.has_area() and root.get_visible_rect().grow(.1).encloses(rect)

func single_advance()->bool:
	if not await open_hub() or not await choose("About Inez Rios"):return false
	var screen:PadScreen=game.hud.screen
	for i in 180:
		if game.conversation.active and game.conversation.replies.size()==1 and Talk.options(game).is_empty() and screen.kind=="talk" and screen.hush<=0. and screen.parting<=0. and screen.spots.size()==1:break
		await process_frame
	if not check(game.conversation.active and game.conversation.replies.size()==1 and Talk.options(game).is_empty() and screen.spots.size()==1 and "Inez mended this coat" in game.modal,"actual unnumbered one-reply conversation line and painted advance area"):return false
	var rect:Rect2=screen.get_global_transform_with_canvas()*screen.spots[0].rect
	if not check(bounds(rect),"actual one-reply advance area in phone viewport"):return false
	var point:=rect.get_center();var before:Dictionary=stable()
	touch(4,point,true);await frames(6)
	if not check(stable()==before,"one-reply touch down alone cannot advance"):return false
	touch(4,point,false,true);await frames(4)
	if not check(stable()==before,"one-reply canceled release cannot advance"):return false
	touch(4,point,true);touch(4,point,false);await frames(12)
	var options:Array=Talk.options(game)
	if not check(game.conversation.active and "second ledger" in game.modal and options.size()==3 and options.any(func(line):return "every driver" in line) and options.any(func(line):return "in private" in line) and options.any(func(line):return "Hold off" in line) and game.story.snapshot()==before.story and game.convoy.snapshot()==before.convoy and not mark_set(),"actual one-reply matching touch release advances exactly one line"):return false
	await tap(KEY_ESCAPE);await frames(30)
	return check(not game.conversation.active and not mark_set(),"actual one-reply probe closed without choosing either branch")

func touch_back()->bool:
	var t:Thumbs=game.front.thumbs
	for i in 90:
		if t.mode=="talk" and game.hud.screen.hush<=0. and not game.hud.screen.spots.is_empty():break
		await process_frame
	var point:=Vector2.INF
	for pad in t.pads:
		if pad.id=="Escape" and pad.text=="BACK":point=t.get_global_transform_with_canvas()*pad.at;break
	if not check(point.is_finite() and root.get_visible_rect().has_point(point) and game.conversation.active,"actual visible touch Back pad in ordinary talk"):return false
	var before:Dictionary=stable();var outside:=Vector2(3,3)
	touch(6,point,true);await frames(6)
	if not check(stable()==before,"touch Back finger-down alone leaves real talk open"):return false
	touch(6,point,false,true);await frames(6)
	if not check(stable()==before,"canceled Back release leaves real talk open"):return false
	touch(6,point,true);drag(6,point,outside);drag(6,outside,point);touch(6,point,false);await frames(6)
	if not check(stable()==before,"drag off Back then reenter cannot close talk"):return false
	touch(6,point,true);touch(6,point,false);await frames(30)
	return check(not game.conversation.active and game.modal.is_empty() and game.story.snapshot()==before.story and game.convoy.snapshot()==before.convoy,"actual matching touch Back release closes real talk without choice")

func pending_back()->bool:
	if not await open_hub():return false
	var actual_row:Rect2=await choose_rect("About Inez Rios")
	var t:Thumbs=game.front.thumbs
	var screen:PadScreen=game.hud.screen
	var c=game.conversation
	var point:=Vector2.INF
	for pad in t.pads:
		if pad.id=="Escape" and pad.text=="BACK":point=t.get_global_transform_with_canvas()*pad.at;break
	var prior_paint:Dictionary=screen.touch_talk_painted.duplicate(true)
	var prior_revision:int=c.line_revision
	var generation:int=c.generation
	var rows:Array=Talk.options(game)
	var index:int=-1
	for i in rows.size():
		if "About Inez Rios" in rows[i]:index=i;break
	if not check(bounds(actual_row) and index>=0 and point.is_finite() and root.get_visible_rect().has_point(point) and c.active and t.mode=="talk" and not prior_paint.is_empty() and prior_paint.revision==prior_revision,"actual painted Mara hub and visible Back before pending transition"):return false
	# Normal actual keyboard selection from the numbered hub, synchronously
	# sample the new live line before awaiting a process/repaint. A new
	# unpainted line is distinct from truly empty replies or active hush.
	key(KEY_1+index,true);key(KEY_1+index,false)
	var painted:Dictionary=screen.touch_talk_painted
	var live_revision:int=c.line_revision
	var painted_revision:int=int(painted.get("revision",-1))
	var reply_count:int=c.replies.size()
	var variant:String="empty_reply" if reply_count==0 else "hush" if screen.hush>0. else "unpainted_live_revision" if painted_revision==prior_revision and live_revision!=painted_revision else "unobserved"
	print("S25_TALK_PENDING_LIVE variant=",variant," previous_revision=",prior_revision," live_revision=",live_revision," painted_revision=",painted_revision," hush=",screen.hush," reply_count=",reply_count," mode=",t.mode," viewport=",root.get_visible_rect()," back_point=",point)
	if not check(c.active and generation==c.generation and live_revision==prior_revision+1 and t.mode=="talk" and screen.current()=="talk" and variant!="unobserved" and not mark_set(),"actual Back pad exists on genuine awaiting fading or unpainted ordinary line"):return false
	var before:Dictionary=stable()
	touch(6,point,true);touch(6,point,false,true)
	if not check(c.active and c.generation==generation and c.line_revision==live_revision and game.story.snapshot()==before.story and game.convoy.snapshot()==before.convoy and not mark_set(),"pending dialogue Back press/cancel leaves talk open"):return false
	touch(6,point,true);touch(6,point,false);await frames(30)
	return check(not c.active and game.modal.is_empty() and game.story.snapshot()==before.story,"matching touch Back dismisses actual awaiting fading or unpainted ordinary talk")

func stale_talk()->bool:
	if not await pending_back() or not await single_advance() or not await open_hub():return false
	var old:Rect2=await choose_rect("About Inez Rios")
	if not check(bounds(old),"actual painted source row in phone viewport"):return false
	var point:=old.get_center()
	var before:Dictionary=stable()
	touch(3,point,true);await frames()
	if not check(stable()==before,"conversation row finger-down alone does not activate"):return false
	# Keyboard intentionally changes the real line while the old owning
	# finger is down; it remains an ordinary path, not a test state write.
	if not await choose("Where should I stand"):return false
	for i in 90:
		if game.conversation.active and game.modal!=before.modal and not game.conversation.replies.is_empty():break
		await process_frame
	if not check(game.conversation.active and game.modal!=before.modal and not game.conversation.replies.is_empty(),"actual keyboard changes line while talk remains active"):return false
	await frames(12)
	var next:Dictionary=stable()
	touch(3,point,false);await frames(12)
	if not check(stable()==next,"stale owning release cannot advance a different ordinary line"):return false
	if not await touch_back():return false
	if not await open_hub():return false
	await tap(KEY_ESCAPE);await frames(30)
	return check(not game.conversation.active and not mark_set(),"keyboard Back still closes ordinary talk")

func branch_screen()->bool:
	if not await ask_mara("idea about Inez"):return false
	# The actual authored first coat line has one advance and no choices.
	# Advance only that ordinary unnumbered line, never any response, until
	# the real next ledger line publishes both intended branch options.
	for i in 8:
		await frames(4)
		if not game.conversation.active or mark_set():return false
		var rows:Array=Talk.options(game)
		if not rows.is_empty():
			return check(rows.size()==3 and rows.any(func(line):return "every driver" in line) and rows.any(func(line):return "in private" in line) and rows.any(func(line):return "Hold off" in line) and not mark_set(),"ordinary actual gate/clinic choice labels before touch") and check(game.conversation.active and not mark_set(),"ordinary initial Inez choice before either mark")
		if game.conversation.replies.size()==1:
			await tap(KEY_1)
		elif not game.conversation.replies.is_empty():return false
	return check(false,"ordinary actual two branch response rows unavailable")

func expected_shutdown(host)->void:
	await frames(30)
	host.closing=true;host.set_process_input(false);paused=true
	for type in ["AudioStreamPlayer","AudioStreamPlayer3D","AudioStreamPlayer2D"]:
		for audio in host.find_children("*",type,true,false):audio.stop();audio.stream=null
	await create_timer(.18,true,false,true).timeout
	print("S25_TALK_EXPECTED_BASELINE_STOCK_CLEANUP exit=1")
	quit(1)

func trial()->bool:
	if mode=="candidate" and not await stale_talk():return false
	if not await branch_screen():return false
	var rect:Rect2=await choose_rect("every driver" if path=="gate" else "in private")
	var other:Rect2=await choose_rect("in private" if path=="gate" else "every driver")
	if not (bounds(rect) and bounds(other) and not rect.intersects(other)):
		print("S25_TALK_ACTUAL_ROW_DIAGNOSTIC branch=",path," viewport=",root.get_visible_rect()," wanted=",rect," other=",other," actual_options=",Talk.options(game)," actual_spots=",game.hud.screen.spots," actual_dialogue=",game.modal)
	if not check(bounds(rect) and bounds(other) and not rect.intersects(other),"actual distinct visible choice hit rows within landscape phone viewport"):return false
	var target:=rect.get_center();var elsewhere:=other.get_center();var outside:=Vector2(3,3)
	if not check(not rect.has_point(outside),"ordinary drag-off point outside choice row"):return false
	var before:Dictionary=stable()
	touch(7,target,true);await frames(8)
	if mode=="baseline":
		if not check(game.story.has("inez_"+path) and not game.story.has("inez_"+("clinic" if path=="gate" else "gate")) and game.convoy.snapshot()==before.convoy and game.bag.stock==before.stock and game.progress.snapshot()==before.progress,"actual old touch commits exclusive story mark on finger-down before release"):return false
		touch(7,target,false,true);await frames(6)
		if not check(game.story.has("inez_"+path),"actual canceled old choice cannot undo committed mark"):return false
		expected_negative=true
		return check(false,"actual ordinary talk touch committed on finger-down")
	if not check(stable()==before,"owning finger-down leaves ordinary choice untouched"):return false
	touch(8,elsewhere,true);touch(8,elsewhere,false);await frames(6)
	if not check(stable()==before,"second finger cannot activate competing story choice"):return false
	touch(7,target,false,true);await frames(6)
	if not check(stable()==before,"canceled owner release leaves both story choices open"):return false
	touch(7,target,true);drag(7,target,outside);drag(7,outside,target);touch(7,target,false);await frames(6)
	if not check(stable()==before,"drag outside then reenter never rearms actual choice"):return false
	touch(7,target,true);touch(7,elsewhere,false);await frames(6)
	if not check(stable()==before,"release on different option cannot choose either"):return false
	touch(7,target,true);await frames(4)
	if not check(stable()==before,"fresh matching press alone still does not activate"):return false
	touch(7,target,false);await frames(12)
	var mark:="inez_"+path
	if not check(game.story.has(mark) and not game.story.has("inez_"+("clinic" if path=="gate" else "gate")) and game.story.order==before.story.order and game.convoy.snapshot()==before.convoy and game.bag.stock==before.stock and game.progress.snapshot()==before.progress,"one matching release commits only actual intended branch, no crew or resource changes"):return false
	if not await finish():return false
	await tap(KEY_F5);await frames(12)
	var disk:=SaveManager.decode(FileAccess.get_file_as_string(ConvoyState.SLOT))
	if not check(not disk.is_empty() and disk.runtime.story.marks.count(mark)==1 and disk.runtime.story.order==before.story.order,"ordinary save holds exact single selected mark"):return false
	await tap(KEY_F9);await frames(12)
	return check(w.overlay.report=="Checkpoint loaded" and game.story.has(mark) and game.story.snapshot().marks.count(mark)==1 and game.convoy.snapshot()==before.convoy and game.bag.stock==before.stock,"ordinary reload preserves chosen branch and convoy stock")

func run()->void:
	var scratch:=OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if mode not in ["baseline","candidate"] or path not in ["gate","clinic"] or OS.get_environment("LONESTAR_TOUCH").is_empty() or scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/") or FileAccess.file_exists(ConvoyState.SLOT):quit(2);return
	root.size=Vector2i(844,390) if path=="gate" else Vector2i(915,412)
	await process_frame
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))!=OK:quit(2);return
	await scene_changed;await process_frame
	var host=current_scene
	if not check(is_instance_valid(host.startup) and host.startup.title.visible and host.startup.title.cursor=="new","actual ordinary new campaign title"):quit(1);return
	await tap(KEY_ENTER)
	for i in 30000:
		if is_instance_valid(host.game) and is_instance_valid(host.game.watch) and not host.menu.loading:break
		await process_frame
	if not is_instance_valid(host.game) or not is_instance_valid(host.game.watch):quit(1);return
	game=host.game;w=game.watch
	if not await handover() or not await night() or not await trial():
		if expected_negative:await expected_shutdown(host)
		else:quit(1)
		return
	await frames(30)
	print("S25_TALK_ORDINARY_NATIVE_RESULT branch=",path," mode=",mode," failures=0 scope=ordinary_real_phone_touch_ownership_save_not_device_benchmark")
	await host.shutdown()
