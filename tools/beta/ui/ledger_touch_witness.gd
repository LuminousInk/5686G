extends SceneTree

# Production host routing, actual main.tscn/Game, actual player/save state.
# Do not boot the photo desk; this witness tests the ledger, not travel.
class Host:
	extends "res://beta/start.gd"
	func _ready():
		process_mode=Node.PROCESS_MODE_ALWAYS
		set_process(false)
		set_process_input(false)
		menu.opened=false
		var scene=load("res://main.tscn").instantiate()
		scene.process_mode=Node.PROCESS_MODE_PAUSABLE
		add_child(scene)
		game=scene.get_node("Game")
		add_child(mail)
		mail.add_child(mail.chime)
		var layer:=CanvasLayer.new()
		layer.layer=110
		add_child(layer)
		layer.add_child(mail.ledger)
		mail.ledger.mail=mail
		mail.setup(game)
		tick=voice("click",false)

func state(game) -> String:
	return JSON.stringify({"inventory":SaveManager.rows(game.bag),
		"progress":game.progress.snapshot(),"sectors":game.saves.deltas.changes(),
		"looted":game.looted.keys(),"junk":game.pad.junk.duplicate(),
		"quest_flags":game.ticket.quest.flags.duplicate(),
		"quest_history":game.ticket.quest.history.duplicate(),
		"merchant":SaveManager.rows(game.ticket.merchant),
		"slot_exists":FileAccess.file_exists(game.saves.slot),
		"slot_sha":FileAccess.get_sha256(game.saves.slot) if FileAccess.file_exists(game.saves.slot) else ""},"",true,true)

var checked := 0
var failures := 0

func _initialize():
	call_deferred("run")

func expect(ok: bool, label: String):
	checked+=1
	if not ok:
		failures+=1
		push_error(label)

func at(ledger, design: Vector2) -> Vector2:
	var k:=minf(ledger.size.x/1280,ledger.size.y/720)
	return ledger.get_global_transform_with_canvas()*((ledger.size-Vector2(1280,720)*k)*.5+design*k)

func tap(host, point:Vector2, index:=0, pressed:=true, emulated:=false, canceled:=false):
	var event:=InputEventScreenTouch.new()
	event.index=index
	event.position=point
	event.pressed=pressed
	event.canceled=canceled
	event.device=InputEvent.DEVICE_ID_EMULATION if emulated else 0
	host._input(event)

func click(host, point:Vector2, pressed:=true, emulated:=false):
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.position=point
	event.pressed=pressed
	event.device=InputEvent.DEVICE_ID_EMULATION if emulated else 0
	host._input(event)

func key(host, code:Key, echo:=false):
	var event:=InputEventKey.new()
	event.keycode=code
	event.pressed=true
	event.echo=echo
	host._input(event)

func test_size(size:Vector2i):
	var vp:=SubViewport.new()
	vp.size=size
	root.add_child(vp)
	var host:=Host.new()
	vp.add_child(host)
	await process_frame
	var l=host.mail.ledger
	expect(l.size==Vector2(size),"actual full-screen ledger size "+str(size))
	host.game.saves.slot="user://ledger-native-witness-%d.json" % size.x
	expect(host.game.saves.save_game() and FileAccess.file_exists(host.game.saves.slot),"actual initial checkpoint written")
	l.show_file(0,"+10 caps     +10 XP")
	var save_before:String=state(host.game)
	expect(host.mail.mail_open and paused and host.game.modal==" ","open modal")
	expect(host.game is Node3D and host.game.player is FPSController and host.game.saves != null,"actual production Game and player")
	var prev:=at(l,Vector2(385,651))
	var next:=at(l,Vector2(640,651))
	var close:=at(l,Vector2(895,651))
	var outside:=at(l,Vector2(760,340))
	expect(l.hit_command(prev)==-1 and l.hit_command(next)==1 and l.hit_command(close)==2,"centered exact tap transform")
	tap(host,next)
	click(host,next,true,true)
	expect(l.page==0 and l.receipt=="+10 caps     +10 XP","press only, duplicate no effect")
	tap(host,next,0,false)
	click(host,next,false,true)
	expect(l.page==1 and l.receipt=="","touch next exactly once; parity receipt")
	click(host,prev)
	tap(host,prev,0,true,true)
	click(host,prev,false)
	tap(host,prev,0,false,true)
	expect(l.page==0,"mouse previous exactly once")
	tap(host,next,0,true)
	tap(host,prev,1,true)
	tap(host,prev,1,false)
	tap(host,outside,0,false)
	expect(l.page==0,"second pointer and release outside ignored")
	tap(host,next,0,true)
	tap(host,next,0,false,false,true)
	expect(l.page==0,"canceled touch ignored")
	click(host,outside)
	click(host,outside,false)
	expect(l.page==0,"outside mouse ignored")
	key(host,KEY_LEFT)
	expect(l.page==4,"keyboard wrap previous")
	key(host,KEY_RIGHT)
	expect(l.page==0,"keyboard wrap next")
	key(host,KEY_RIGHT,true)
	expect(l.page==0,"keyboard echo ignored")
	tap(host,close)
	click(host,close,true,true)
	expect(host.mail.mail_open and paused,"close waits release")
	tap(host,close,0,false)
	expect(not host.mail.mail_open and not paused and host.game.modal=="" and not l.visible,"real close_mail unpauses")
	expect(state(host.game)==save_before,"actual inventory, progression, quest, sector deltas and save bytes unchanged")
	l.show_file(2)
	key(host,KEY_F3)
	expect(not host.mail.mail_open and not l.visible,"existing keyboard F3 close")
	host.menu.free()
	host.guide.free()
	vp.queue_free()
	await process_frame

func run():
	await test_size(Vector2i(640,360))
	await test_size(Vector2i(844,390))
	print("LEDGER_TOUCH_WITNESS %s %d/%d" % ["PASS" if failures==0 else "HOLD",checked-failures,checked])
	quit(0 if failures==0 and checked==36 else 1)
