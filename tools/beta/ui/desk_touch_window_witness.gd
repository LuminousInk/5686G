extends SceneTree

const GEO=preload("res://beta/desk_touch_geometry.gd")
const FONT=preload("res://addons/phantom_camera/fonts/Nunito-Black.ttf")
const NAMES=["Brazos Boneyard","New Austin","Mission San José","River Walk","Fort Worth","Dallas"]
var checks:=0
var failed:=0

# Instrument the real shared geometry using actual Window stretch and font.
# This is a debug Control, not a facsimile of the game or its photographs.
class Probe:
	extends Control
	var presses:=0
	var last_row:=-99
	var draw_frame:={}
	func _ready():
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		mouse_filter=MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		get_window().size_changed.connect(queue_redraw)
	func _draw():
		var frame:=GEO.window_metrics(self)
		draw_frame=frame
		if not frame.compact:
			return
		var scale:Vector2=frame.scale
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE/scale)
		var g:=GEO.layout(frame.pixels)
		draw_rect(Rect2(Vector2.ZERO,frame.pixels),Color.BLACK)
		for i in 6:
			var row:Rect2=g.rows[i]
			draw_rect(row,Color(1,0,0) if i%2==0 else Color(0,1,0))
			draw_string(FONT,Vector2(row.position.x+35,row.get_center().y+5),NAMES[i],
				HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color.WHITE)
		draw_rect(g.resume,Color.BLUE)
		draw_rect(g.quit_running,Color.YELLOW)
	func _input(event):
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			presses+=1
			last_row=GEO.pointer_row(self,event.position,true)

func _initialize():
	call_deferred("run")

func expect(ok:bool,label:String):
	checks+=1
	if not ok:
		failed+=1
		push_error(label)

func is_red(c:Color)->bool:
	return c.r>.7 and c.g<.3 and c.b<.3

func is_green(c:Color)->bool:
	return c.g>.7 and c.r<.3 and c.b<.3

func window_at(probe:Control,physical:Vector2,scale:Vector2)->Vector2:
	return probe.get_viewport().get_screen_transform()*probe.get_global_transform_with_canvas()*(physical/scale)

func click(probe,physical:Vector2,scale:Vector2)->void:
	var pos:=window_at(probe,physical,scale)
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.position=pos
	event.global_position=pos
	event.pressed=true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame
	var up:=InputEventMouseButton.new()
	up.button_index=MOUSE_BUTTON_LEFT
	up.position=pos
	up.global_position=pos
	up.pressed=false
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	await process_frame

func resize_to(_probe:Control,requested:Vector2i)->void:
	root.size=requested
	for i in 8:
		await process_frame
	# Do not force redraw: test production resize subscriptions.
	await RenderingServer.frame_post_draw

func check_mobile(probe,requested:Vector2i)->void:
	await resize_to(probe,requested)
	var frame:=GEO.window_metrics(probe)
	var pixels:Vector2=frame.pixels
	var scale:Vector2=frame.scale
	expect(Vector2i(pixels)==requested and root.size==requested,"actual graphical client size")
	expect(probe.size.x>=1280.0 and probe.size.y>=720.0 and probe.size!=pixels,"packaged logical canvas is large")
	expect(frame.compact and frame.valid and probe.draw_frame.compact,"compact activated in real draw")
	expect(frame.error.x<=1.0 and frame.error.y<=1.0,"native stretch covers actual pixels")
	var image:=root.get_texture().get_image()
	expect(image!=null and image.get_size()==requested,"real native framebuffer size")
	if image==null or image.get_size()!=requested or not frame.compact:
		return
	var g:=GEO.layout(pixels)
	for i in 6:
		var row:Rect2=g.rows[i]
		var a:=window_at(probe,row.position,scale)
		var b:=window_at(probe,row.end,scale)
		expect(absf((b-a).y-row.size.y)<.05 and (b-a).y>=43.99 and absf((b-a).x-row.size.x)<.05,"actual projected row "+str(i))
		var sample_x:=int(row.position.x+1)
		var visible:=0
		for y in range(int(row.position.y),int(row.end.y)):
			var color:=image.get_pixel(sample_x,y)
			if is_red(color) if i%2==0 else is_green(color):
				visible+=1
		expect(visible==int(row.size.y),"physical strip pixels "+str(i))
		var before:int=probe.presses
		await click(probe,row.get_center(),scale)
		expect(probe.presses==before+1 and probe.last_row==i,"actual graphical input mapped once "+str(i))
		var text_width:=FONT.get_string_size(NAMES[i],HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
		expect(text_width<=row.size.x-55.0,"exact owner font fits row "+str(i))
	for item in [[g.resume,-1],[g.quit_running,-2]]:
		var rect:Rect2=item[0]
		var a:=window_at(probe,rect.position,scale)
		var b:=window_at(probe,rect.end,scale)
		expect(absf((b-a).y-44.0)<.05 and (b-a).y>=43.99,"actual projected footer")
		var c:=image.get_pixel(int(rect.get_center().x),int(rect.get_center().y))
		expect((c.b>.7 and c.r<.3) if item[1]==-1 else (c.r>.7 and c.g>.7),"visible footer")
		var before:int=probe.presses
		await click(probe,rect.get_center(),scale)
		expect(probe.presses==before+1 and probe.last_row==item[1],"actual graphical footer input")
	await click(probe,g.right.get_center(),scale)
	expect(probe.last_row==-10,"right pane not a destination")
	print(JSON.stringify({"physical":[pixels.x,pixels.y],"logical":[probe.size.x,probe.size.y],
		"native_scale":[scale.x,scale.y],"row":g.row_height,"footer":44,
		"stretch":str(root.get_stretch_transform())}))

func run():
	expect(DisplayServer.get_name()!="headless","must use real graphical Xvfb window")
	expect(root.content_scale_size==Vector2i(1280,720) and root.content_scale_mode==Window.CONTENT_SCALE_MODE_CANVAS_ITEMS and root.content_scale_aspect==Window.CONTENT_SCALE_ASPECT_EXPAND,"exact owner packaged stretch")
	var layer:=CanvasLayer.new()
	root.add_child(layer)
	var probe:=Probe.new()
	layer.add_child(probe)
	await check_mobile(probe,Vector2i(640,360))
	await check_mobile(probe,Vector2i(844,390))
	await resize_to(probe,Vector2i(1280,720))
	var desktop:=GEO.window_metrics(probe)
	expect(root.size==Vector2i(1280,720) and desktop.pixels==Vector2(1280,720),"actual desktop size restored")
	expect(not desktop.compact and not probe.draw_frame.compact,"desktop original branch retained")
	expect(probe.size==Vector2(1280,720),"desktop logical unchanged")
	print("DESK_STRETCH_WITNESS %s %d/%d"%["PASS" if failed==0 else "HOLD",checks-failed,checks])
	quit(0 if failed==0 and checks==77 else 1)
