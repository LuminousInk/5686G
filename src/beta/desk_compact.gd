extends RefCounted
# Same photos and names for narrow landscape windows.
static func draw_compact(desk, pixels: Vector2) -> void:
	var g: Dictionary = desk.TOUCH_GEOMETRY.layout(pixels)
	var pane: Rect2 = g.right
	var stop: Array = desk.display_stop(desk.selected)
	desk.draw_rect(Rect2(Vector2.ZERO,pixels),desk.INK)
	var picture := Rect2(pane.position,Vector2(pane.size.x,minf(pane.size.y*.52,pane.size.y-145.0)))
	# A0 media.preview may provide the actual photo, artifact or atlas texture.
	var texture: Texture2D = desk.images[desk.selected]
	var tex: Vector2 = texture.get_size()
	var crop := Vector2(minf(tex.x,tex.y*picture.size.x/picture.size.y),
		minf(tex.y,tex.x*picture.size.y/picture.size.x))
	desk.draw_texture_rect_region(texture,picture,Rect2((tex-crop)*.5,crop))
	desk.draw_rect(Rect2(pane.position,Vector2(pane.size.x,52)),Color("10191bcc"))
	desk.label(pane.position.x+10,25,"LONE STAR",19,desk.GOLD)
	desk.label(pane.position.x+10,44,"NIGHT MAIL / %d OF 5"%desk.mail.count() if desk.mail else ("CAMPAIGN  /  FREE EXPLORE" if desk.campaign_entry() else "SELECT A DESTINATION"),12,desk.MILK)
	var y := picture.end.y+22
	desk.label(pane.position.x+10,y,stop[2],13,desk.GOLD)
	desk.label(pane.position.x+10,y+24,stop[3],19)
	var width := pane.size.x-20
	desk.draw_multiline_string(desk.NORMAL,Vector2(pane.position.x+10,y+44),stop[4],
		HORIZONTAL_ALIGNMENT_LEFT,width,14,2,desk.MILK)
	desk.draw_multiline_string(desk.NORMAL,Vector2(pane.position.x+10,y+80),
		stop[5] if desk.selected==0 else "Find the amber courier lamp. Press E to read.",
		HORIZONTAL_ALIGNMENT_LEFT,width,14,2,desk.MILK)
	for i in desk.STOPS.size():
		var rect: Rect2 = g.rows[i]
		var active: bool = desk.selected==i
		desk.draw_rect(rect,desk.GOLD if active else Color("1b292a"))
		desk.draw_rect(rect,Color("415051"),false,1)
		var mid := rect.get_center().y+5
		desk.label(rect.position.x+9,mid,"%02d"%(i+1),13,desk.INK if active else desk.DIM)
		desk.label(rect.position.x+35,mid,desk.display_stop(i)[1],16,desk.INK if active else desk.MILK)
		if i>0 and desk.mail and desk.mail.recovered("river_walk" if i==3 else desk.STOPS[i][0]):
			desk.star(Vector2(rect.end.x-17,rect.get_center().y),7,desk.INK if active else desk.GOLD)
	if desk.running:
		draw_compact_button(desk,g.resume,"Resume",desk.hover==-1)
	var quit_rect: Rect2 = g.quit_running if desk.running else g.quit_initial
	draw_compact_button(desk,quit_rect,"Quit now?" if desk.confirming else "Quit",desk.hover==-2)
	if desk.hint:
		var banner := Rect2(pane.position,Vector2(pane.size.x,58))
		desk.draw_rect(banner,desk.INK)
		desk.draw_multiline_string(desk.HEAVY,pane.position+Vector2(10,20),
			desk.hint,HORIZONTAL_ALIGNMENT_LEFT,
			pane.size.x-20,14,2,desk.GOLD)


static func draw_compact_button(desk, rect: Rect2, caption: String, active: bool) -> void:
	desk.draw_rect(rect,desk.GOLD if active else Color("1b292a"))
	desk.draw_rect(rect,Color("415051"),false,1)
	var w: float = desk.HEAVY.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
	desk.label(rect.get_center().x-w*.5,rect.get_center().y+6,caption,17,desk.INK if active else desk.MILK)
