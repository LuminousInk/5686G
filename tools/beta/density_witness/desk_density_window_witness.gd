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
	var qa_density:=1.0 # test-only fixture; not present in production desk
	var touch_presses:=0
	var last_touch_row:=-99
	func _ready():
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		mouse_filter=MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		get_window().size_changed.connect(queue_redraw)
	func _draw():
		var frame:=GEO.metrics_for_density(self,qa_density)
		draw_frame=frame
		if not frame.compact:
			return
		var scale:Vector2=frame.layout_scale
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE/scale)
		var g:=GEO.layout(frame.units)
		draw_rect(Rect2(Vector2.ZERO,frame.units),Color.BLACK)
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
			last_row=GEO.pointer_row_for_metrics(self,event.position,true,GEO.metrics_for_density(self,qa_density))
		elif event is InputEventScreenTouch and event.pressed:
			touch_presses+=1
			last_touch_row=GEO.pointer_row_for_metrics(self,event.position,true,GEO.metrics_for_density(self,qa_density))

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

func tap_screen(probe,units:Vector2,scale:Vector2)->void:
	var pos:=window_at(probe,units,scale)
	var event:=InputEventScreenTouch.new()
	event.index=0
	event.position=pos
	event.pressed=true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame
	var up:=InputEventScreenTouch.new()
	up.index=0
	up.position=pos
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

func check_mobile(probe,requested:Vector2i,dpi:int)->void:
	probe.qa_density=GEO.density_for_android(true,dpi)
	await resize_to(probe,requested)
	var frame:=GEO.metrics_for_density(probe,probe.qa_density)
	var pixels:Vector2=frame.pixels
	var units:Vector2=frame.units
	var scale:Vector2=frame.layout_scale
	var density:float=frame.density
	expect(absf(density-float(dpi)/160.0)<.00001,"exact injected Android density")
	expect(units.distance_to(Vector2(914.285714,411.428571))<.001,"expected logical dp dimensions")
	expect(Vector2i(pixels)==requested and root.size==requested,"actual graphical client size")
	expect(probe.size.x>=1280.0 and probe.size.y>=720.0 and probe.size!=units,"packaged logical canvas is large")
	expect(frame.compact and frame.valid and probe.draw_frame.compact,"compact activated in real draw")
	expect(frame.error.x<=1.0 and frame.error.y<=1.0,"native stretch covers actual pixels")
	var image:=root.get_texture().get_image()
	expect(image!=null and image.get_size()==requested,"real native framebuffer size")
	if image==null or image.get_size()!=requested or not frame.compact:
		return
	# Actual framebuffer evidence of the instrumented shared geometry only.
	var capture_dir:=OS.get_environment("DENSITY_QA_DIR")
	var capture_name:="density-%dx%d-%ddpi-debug.png"%[requested.x,requested.y,dpi]
	if capture_dir.is_empty() or not DirAccess.dir_exists_absolute(capture_dir):
		failed+=1
		push_error("missing explicit QA artifact directory")
	elif image.save_png(capture_dir.path_join(capture_name))!=OK:
		failed+=1
		push_error("native framebuffer screenshot save failed")
	var g:=GEO.layout(units)
	for i in 6:
		var row:Rect2=g.rows[i]
		var a:=window_at(probe,row.position,scale)
		var b:=window_at(probe,row.end,scale)
		expect(absf((b-a).y-row.size.y*density)<.05 and (b-a).y/density>=43.99 and absf((b-a).x-row.size.x*density)<.05,"actual projected row "+str(i))
		var sample_x:=int(row.position.x*density+2)
		var visible:=0
		for y in range(int(floorf(row.position.y*density)),int(ceilf(row.end.y*density))):
			var color:=image.get_pixel(sample_x,y)
			if is_red(color) if i%2==0 else is_green(color):
				visible+=1
		expect(absf(float(visible)-row.size.y*density)<=1.1 and float(visible)/density>=44.0,"physical strip density "+str(i))
		var before:int=probe.presses
		await click(probe,row.get_center(),scale)
		expect(probe.presses==before+1 and probe.last_row==i,"actual graphical input mapped once "+str(i))
		var text_width:=FONT.get_string_size(NAMES[i],HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
		expect(text_width<=row.size.x-55.0,"exact owner font fits row "+str(i))
	for item in [[g.resume,-1],[g.quit_running,-2]]:
		var rect:Rect2=item[0]
		var a:=window_at(probe,rect.position,scale)
		var b:=window_at(probe,rect.end,scale)
		expect(absf((b-a).y-44.0*density)<.05 and (b-a).y/density>=43.99,"actual projected footer")
		var c:=image.get_pixel(int(rect.get_center().x*density),int(rect.get_center().y*density))
		expect((c.b>.7 and c.r<.3) if item[1]==-1 else (c.r>.7 and c.g>.7),"visible footer")
		var before:int=probe.presses
		await click(probe,rect.get_center(),scale)
		expect(probe.presses==before+1 and probe.last_row==item[1],"actual graphical footer input")
	await click(probe,g.right.get_center(),scale)
	expect(probe.last_row==-10,"right pane not a destination")
	var old_touch:int=probe.touch_presses
	var old_mouse:int=probe.presses
	await tap_screen(probe,g.rows[2].get_center(),scale)
	expect(probe.touch_presses==old_touch+1 and probe.last_touch_row==2,"actual synthetic touch transformed once")
	expect(probe.presses-old_mouse<=1 and (probe.presses==old_mouse or probe.last_row==2),"emulated mouse if generated maps same row")
	print(JSON.stringify({"physical":[pixels.x,pixels.y],"logical":[probe.size.x,probe.size.y],
		"native_scale":[frame.scale.x,frame.scale.y],"layout_scale":[scale.x,scale.y],
		"density":density,"dp":[units.x,units.y],"row_dp":g.row_height,"footer_dp":44,
		"stretch":str(root.get_stretch_transform())}))

func run():
	expect(DisplayServer.get_name()!="headless","must use real graphical Xvfb window")
	expect(root.content_scale_size==Vector2i(1280,720) and root.content_scale_mode==Window.CONTENT_SCALE_MODE_CANVAS_ITEMS and root.content_scale_aspect==Window.CONTENT_SCALE_ASPECT_EXPAND,"exact owner packaged stretch")
	var layer:=CanvasLayer.new()
	root.add_child(layer)
	var probe:=Probe.new()
	layer.add_child(probe)
	await check_mobile(probe,Vector2i(2400,1080),420)
	await check_mobile(probe,Vector2i(1600,720),280)
	probe.qa_density=1.0
	expect(GEO.density_for_android(false,420)==1.0 and GEO.density_for_android(true,0)==1.0,"desktop and invalid-DPI fallback unchanged")
	await resize_to(probe,Vector2i(1280,720))
	var desktop:=GEO.window_metrics(probe)
	expect(root.size==Vector2i(1280,720) and desktop.pixels==Vector2(1280,720),"actual desktop size restored")
	expect(not desktop.compact and not probe.draw_frame.compact,"desktop original branch retained")
	expect(probe.size==Vector2(1280,720),"desktop logical unchanged")
	print("DESK_DENSITY_WITNESS %s %d/%d"%["PASS" if failed==0 else "HOLD",checks-failed,checks])
	quit(0 if failed==0 and checks==86 else 1)
