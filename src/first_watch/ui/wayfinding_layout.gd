extends RefCounted

# All geometry is in the Watch canvas. A stretched phone viewport can be four
# times its window size, so scale the type, padding and gaps together.
const Display = preload("res://first_watch/ui/display.gd")
const Walk = preload("res://gameplay/thumbs_portrait_layout.gd")
const BREAKS = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
var size := Vector2.ZERO
var unit := 1.
var blocked: Array[Rect2] = []
var cards := {}


func begin(view: Vector2, physical: Vector2, hits: Array[Rect2]) -> void:
	size = view
	unit = maxf(1.,.68*minf(view.x/physical.x,view.y/physical.y))
	blocked = hits.duplicate()
	cards.clear()


static func controls(canvas: Control, thumbs: Thumbs) -> Array[Rect2]:
	var hits: Array[Rect2] = []
	if not is_instance_valid(thumbs) or not thumbs.visible:
		return hits
	var local := canvas.get_global_transform_with_canvas().affine_inverse()*thumbs.get_global_transform_with_canvas()
	for button in thumbs.pads:
		var radius: float = button.r*1.18
		hits.append(local*Rect2(button.at-Vector2.ONE*radius,Vector2.ONE*radius*2.))
	if thumbs.mode=="walk":
		var at := thumbs.root if thumbs.stick>=0 else Walk.stick_center(thumbs.size)
		var radius := Walk.stick_radius(thumbs.size)
		hits.append(local*Rect2(at-Vector2.ONE*radius,Vector2.ONE*radius*2.))
		if thumbs.stick>=0:
			var scale := Walk.stick_draw_unit(thumbs.size)
			var knob := at+thumbs.axis*(70. if thumbs.sprint else 54.)*scale
			hits.append(local*Rect2(knob-Vector2.ONE*27.*scale,Vector2.ONE*54.*scale))
	return hits


# After dawn the regular field HUD and the Watch share the same viewport.
# Read its visible controls in place without changing any field HUD state.
func reserve_field_hud(canvas: Control, hud) -> void:
	if not is_instance_valid(hud) or not hud.visible:
		return
	var art: HudArt = hud.art
	var local := canvas.get_global_transform_with_canvas().affine_inverse()*art.get_global_transform_with_canvas()
	for id in hud.labels:
		var label: Label = hud.labels[id]
		if id!="foe" and label.is_visible_in_tree() and label.text:
			blocked.append(local*label.get_rect().grow(label.get_theme_constant("outline_size")))
	for bracket in [art.left,art.right]:
		if bracket.has_area():
			blocked.append(local*bracket)
	if art.foe>=0.:
		blocked.append(local*Rect2(art.size.x*.5-118.*art.unit,art.foe_top+18.*art.unit,236.*art.unit,18.*art.unit))
	if art.sight:
		var center := (art.size*.5).floor()-Vector2.DOWN*roundf(art.climb)
		var radius := maxf(18.,art.spread+13.)
		blocked.append(local*Rect2(center-Vector2.ONE*radius,Vector2.ONE*radius*2.))


func clear_of_controls(rect: Rect2) -> bool:
	for hit in blocked:
		if rect.intersects(hit):
			return false
	return true


# Keep a label on its preferred baseline when possible. Otherwise try each
# free strip directly above or below a live button or higher priority label.
func place(extent: Vector2, center: Vector2, keep_x := false) -> Rect2:
	var gap := 7.*unit
	var edge := Vector2.ONE*gap
	var limit := size-extent-edge
	if limit.x<gap or limit.y<gap:
		return Rect2()
	var origin := (center-extent*.5).clamp(edge,limit)
	var preferred := Rect2(origin,extent)
	if clear_of_controls(preferred.grow(gap-.5)):
		return preferred
	var columns := [origin.x,gap,limit.x,(size.x-extent.x)*.5]
	if keep_x:
		# The label may slide sideways, but its arrow keeps the real bearing.
		var half := 14.*unit
		var left := maxf(gap,center.x+half-extent.x)
		var right := minf(limit.x,center.x-half)
		columns = [origin.x,left,right]
		for hit in blocked:
			for x: float in [hit.end.x+gap,hit.position.x-gap-extent.x]:
				if x>left and x<right:
					columns.append(x)
	var rows: Array[float] = [origin.y,gap,limit.y]
	for hit in blocked:
		rows.append(hit.end.y+gap)
		rows.append(hit.position.y-gap-extent.y)
	var best := Rect2()
	var score := INF
	for y in rows:
		if y<gap or y>limit.y:
			continue
		for x: float in columns:
			var candidate := Rect2(x,y,extent.x,extent.y)
			var distance := origin.distance_squared_to(candidate.position)
			if distance<score and clear_of_controls(candidate.grow(gap-.5)):
				score = distance
				best = candidate
	return best


func add(id: String, words: String, center: Vector2, points: int, cap := "", side := 0.) -> void:
	if not words:
		return
	var px := ceili(points*unit)
	var key_width := (62. if cap.length()>1 else 40.)*unit if cap else 0.
	var padding := 12.*unit
	# For an off-screen target the direction matters, not the projected X.
	# A horizontal arrow shares its label's protected area beside the text.
	var side_width := 28.*unit if side else 0.
	var inset := key_width+padding*(3. if cap else 2.)+side_width
	var width := minf(size.x-16.*unit,920.*unit)
	var arrow := 28.*unit if id=="bearing" and not side else 0.
	var natural := ceilf(Display.BODY.get_multiline_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)+2.
	# The narrow strip between the two thumbs can still fit a two-line bearing.
	var spans := [width,size.x*.57,size.x*.42]
	if side:
		spans.append(size.x*.29)
	for span: float in spans:
		var measure := minf(natural,floorf(span-inset))
		if measure<1.:
			continue
		var lines := Display.BODY.get_multiline_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,measure,px,-1,BREAKS)
		var height := maxf(48.*unit if cap else 0.,ceilf(lines.y)+padding)
		var rect := place(Vector2(measure+inset,height+arrow),center,arrow>0.)
		if not rect.has_area():
			continue
		blocked.append(rect)
		rect.size.y -= arrow
		var right := rect.end.x-padding-(side_width if side>0. else 0.)
		var label := Rect2(right-measure,rect.get_center().y-lines.y*.5,measure,lines.y)
		var key := Rect2(rect.position.x+padding,rect.get_center().y-17.*unit,key_width,34.*unit)
		cards[id] = {"rect":rect,"label":label,"words":words,"px":px,"cap":cap,"key":key,"side":side}
		return


# Use the same verb as the live touch button. Keep game.focus() unchanged:
# it also drives the interaction dispatcher and the physical input hints.
static func prompt(action: String, touch: bool, pad: bool) -> Array[String]:
	# T opens the trunk or repairs a wreck on a keyboard. On touch the
	# truck has its own TRUNK target, and the E button calls for a tow.
	if touch or pad:
		action = action.get_slice("    T) ",0)
	if not touch:
		return ["A" if pad else "E",action]
	if action.begins_with("Talk to "):
		return ["TALK",action.trim_prefix("Talk to ")]
	if action.begins_with("Collect ") or action.begins_with("Loot "):
		return ["TAKE",action.substr(action.find(" ")+1)]
	if action.begins_with("Drive"):
		return ["DRIVE","Vehicle"]
	return ["USE",Thumbs.plain(action.trim_prefix("Use "))]


static func compact(text: String) -> String:
	# Keep a quantity with its material when a phone wraps a salvage list.
	var items := text.split("/")
	for i in items.size():
		var item := " ".join(items[i].split(" ",false))
		items[i] = item.replace(" ","\u00a0") if item.get_slice(" ",0).is_valid_int() else item
	return " / ".join(items)


func reserve_warning(physical: Vector2, fault: String, points: int) -> Rect2:
	var ratio := size/physical
	var hits: Array[Rect2] = []
	for hit in blocked:
		hits.append(Rect2(hit.position/ratio,hit.size/ratio))
	var rect := checkpoint_fault_bounds(size,physical,hits)
	if rect.has_area():
		blocked.append(rect)
	else:
		# A held stick or the field HUD may split every full-width strip.
		add("warning",fault,size*Vector2(.5,.2),points)
	return rect


# Keep a two-line persistent save recovery message inside the actual viewport.
# Compact landscape uses the strip between the heading and reticle; portrait
# uses the top strip above its guidance and supply cards.
static func checkpoint_fault_bounds(viewport_size: Vector2, physical_size := Vector2.ZERO, blocked: Array[Rect2] = []) -> Rect2:
	if viewport_size.x<=0. or viewport_size.y<=0.:
		return Rect2()
	# canvas_items stretching gives a small phone a larger logical viewport.
	# Design this warning in actual screen pixels, then convert to local units.
	var physical := physical_size if physical_size.x>0. and physical_size.y>0. else viewport_size
	var ratio := viewport_size/physical
	var margin := 14.
	var width := maxf(0.,minf(412.,physical.x-margin*2.))
	var height := maxf(0.,minf(52.,physical.y-margin*2.))
	var y := margin
	if physical.x<820. and physical.x>=physical.y:
		y = minf(96.,maxf(margin,physical.y-height-margin))
	# Prefer the first completely free physical strip; never cover a live touch hit area.
	var candidates: Array[float] = [y]
	for hit in blocked:
		candidates.append(maxf(y,hit.end.y+5.))
	candidates.sort()
	for top in candidates:
		var candidate_rect := Rect2(physical.x-width-margin,top,width,height)
		if not Rect2(Vector2.ZERO,physical).encloses(candidate_rect):
			continue
		if not blocked.any(func(hit:Rect2):return hit.intersects(candidate_rect)):
			return Rect2(candidate_rect.position*ratio,candidate_rect.size*ratio)
	return Rect2()
