extends RefCounted

# The atlas holds the projection and travel rules. This layer supplies labels only.
const RangeBook = preload("res://world/rangers/range.gd")
const TABLE := "res://world/faction_sites.json"
const OFFSETS := {
	"dealey":Vector2(-74,69), "stockyards":Vector2(-120,-47),
	"nukees":Vector2(-69,-70), "fort_hood":Vector2(10,74),
	"boneyard":Vector2(15,-86), "wattz":Vector2(31,61),
	"capitol":Vector2(-4,-64), "eden":Vector2(16,-79),
	"poseidon":Vector2(150,-36), "mission":Vector2(52,64)
}
const ROLES := {"home":"Your base", "ally":"Alliance base", "independent":"Independent", "enemy":"Hostile"}
var active := false
var district := false
var previous_center := Vector2.ZERO
var previous_zoom := 1.
var previous_layer := false
const LOCAL := {
	"ut":Vector2(-124,-47),"radio":Vector2(112,-81),"east":Vector2(-58,124),
	"capitol":Vector2(132,21),"elgin_switch":Vector2(120,-11),"buda_crossing":Vector2(-119,-6),
	"creedmoor":Vector2(-136,22),"bee_cave":Vector2(-129,0),"brushy_wells":Vector2(130,-9)}
var data: Array = []
var boxes: Dictionary = {}


func button(size: Vector2) -> Rect2:
	return Rect2(size.x-216.,size.y-77.,175.,36.)


func ranch_button(size: Vector2) -> Rect2:
	return Rect2(size.x-216.,size.y-40.,175.,32.)


func toggle_range(map) -> void:
	boxes.clear()
	map.drag = false
	district = not district
	if not district:
		active = previous_layer
		map.center = previous_center
		map.zoom = previous_zoom
		return
	previous_layer = active
	active = true
	previous_center = map.center
	previous_zoom = map.zoom
	fit(map)


func fit(map) -> void:
	map.center = Vector2(0,3357)-Vector2(map.world.position.x,map.world.position.z)
	var area := Vector2(1870,2180)
	var scale := Vector2(map.size)-Vector2(266,251)
	var theta: float = map.bearing()
	var span := area*cos(theta)+Vector2(area.y,area.x)*sin(theta)
	map.zoom = 1.
	map.zoom = clampf(minf(scale.x/span.x,scale.y/span.y)/map.ratio(),1.,96.)


func switch(map) -> void:
	if district:
		toggle_range(map)
		active = true
	else:
		active = not active
	boxes.clear()


func keys(map,key: int) -> bool:
	if key==KEY_T:
		toggle_range(map)
	elif key==KEY_F:
		switch(map)
	elif key==KEY_HOME and district:
		fit(map)
	else:
		return false
	return true


func pressed(map) -> bool:
	if button(map.size).has_point(map.pointer):
		switch(map)
	elif ranch_button(map.size).has_point(map.pointer):
		toggle_range(map)
	else:
		return false
	map.queue_redraw()
	return true


func control(map) -> void:
	var box := button(map.size)
	var hot := box.has_point(map.pointer)
	map.draw_rect(box,Color("534128") if hot or active else Color("213030"))
	map.draw_rect(box,map.GOLD if active or hot else Color("796845"),false,1.)
	var caption := "Show places" if active and not district else "Show factions"
	map.label(box.position+Vector2(15,23),"F    "+caption,map.GOLD,15)
	var route := ranch_button(map.size)
	var hover := route.has_point(map.pointer)
	map.draw_rect(route,Color("534128") if hover or district else Color("213030"))
	map.draw_rect(route,map.GOLD if hover or district else Color("796845"),false,1.)
	map.label(route.position+Vector2(15,21),"T    "+("Return to map" if district else "Ranger posts"),map.GOLD,15)


func status(map) -> String:
	if map.selected:
		return map.selected[0]+"   ·   "+map.selected[1]
	if district:
		return "New Austin    ·    4 posts    ·    2 villages    ·    3 farms"
	return "7 alliance bases    ·    Brotherhood    ·    Ironhide Horde"


func local_sites() -> Array:
	var list := [marker("capitol","State Capitol","Headquarters","Pike and warrants","#ffd06c")]
	for id: String in RangeBook.OFFICES:
		var post: Array = RangeBook.OFFICES[id]
		list.append(marker(id,post[0],post[1],"Ranger post","#f4bd72"))
	for site: Dictionary in RangeBook.sites.values():
		var village: bool = site.kind=="Village"
		list.append(marker(site.id,site.title,site.kind,site.duty,"#e8c9a0" if village else "#92dbc1"))
	return list


func marker(id: String,title: String,job: String,note: String,tint: String) -> Dictionary:
	return {"hq":id,"short":title,"base":job,"area":note,"role":"ally","name":title,"color":tint}


func anchor(id: String) -> Vector2:
	var post: Array = RangeBook.OFFICES[id]
	return Vector2(post[2],post[3])


func subject(map,id: String) -> Vector2:
	if not RangeBook.OFFICES.has(id):
		return map.marker(id)
	return map.project(anchor(id)-Vector2(map.world.position.x,map.world.position.z))


func hit(pt: Vector2) -> String:
	for id: String in boxes:
		if boxes[id].has_point(pt):
			return id
	return ""


func badge(map,pt: Vector2,f: Dictionary,tint: Color) -> void:
	map.draw_circle(pt,11.,map.INK,true,-1.,true)
	if f.role=="home" or (district and f.hq=="capitol"):
		var star := PackedVector2Array()
		for j in 10:
			star.append(pt+Vector2.UP.rotated(PI*j/5.)*(11. if j%2==0 else 5.))
		map.draw_colored_polygon(star,tint)
	elif f.role=="enemy":
		map.draw_colored_polygon(PackedVector2Array([pt+Vector2.UP*9,pt+Vector2.RIGHT*9,
			pt+Vector2.DOWN*9,pt+Vector2.LEFT*9]),tint)
	elif f.role=="independent":
		map.draw_rect(Rect2(pt-Vector2(6,6),Vector2(12,12)),tint)
	else:
		map.draw_arc(pt,6.5,0.,TAU,24,tint,4.,true)
	if f.hq in map.rings():
		map.draw_arc(pt,12.,0.,TAU,28,map.GOLD,1.5,true)


func place(map,f: Dictionary,pt: Vector2,markers: Array[Rect2]) -> Rect2:
	var width := 0.
	var font := ThemeDB.fallback_font
	for text: String in [f.short,f.base]:
		width = maxf(width,font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)
	var size := Vector2(ceilf(width)+23.,51.)
	var offset: Vector2 = LOCAL[f.hq] if district else OFFSETS[f.hq]
	var area := Rect2(Vector2(10,81),map.size-Vector2(20,175))
	var first := Rect2()
	for step in [offset,Vector2(0,-64),Vector2(0,61),Vector2(-120,0),
			Vector2(120,0),Vector2(0,-122),Vector2(0,119),Vector2(-134,-60),Vector2(134,60)]:
		var start: Vector2 = (pt+step-size*.5).clamp(area.position,area.end-size)
		var box := Rect2(start.round(),size)
		if first.size.x==0.:
			first = box
		if markers.any(func(r): return r.intersects(box)):
			continue
		if not boxes.values().any(func(r): return r.intersects(box.grow(5.))):
			return box
	return first


func paint(map) -> void:
	if data.is_empty():
		data = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	boxes.clear()
	var markers: Array[Rect2] = []
	var view := []
	for f: Dictionary in local_sites() if district else data:
		if not district and not map.world.sectors.catalog.has(f.hq):
			continue
		var pt: Vector2 = subject(map,f.hq)
		if not map.in_map(pt):
			continue
		markers.append(Rect2(pt-Vector2(17,17),Vector2(34,34)))
		view.append([f,pt,Color(f.color)])
	for item in view:
		var pt: Vector2 = item[1]
		var box := place(map,item[0],pt,markers)
		boxes[item[0].hq] = box
		var end := pt.clamp(box.position+Vector2(4,4),box.end-Vector2(4,4))
		map.draw_line(pt,end,map.INK,5.,true)
		map.draw_line(pt,end,item[2],2.,true)
	for item in view:
		var f: Dictionary = item[0]
		var pt: Vector2 = item[1]
		var tint: Color = item[2]
		var box: Rect2 = boxes[f.hq]
		map.draw_rect(box,Color("101c1df4"))
		map.draw_rect(Rect2(box.position,Vector2(4,box.size.y)),tint)
		map.label(box.position+Vector2(11,20),f.short,tint,16)
		map.label(box.position+Vector2(11,41),f.base,map.CREAM,14)
		badge(map,pt,f,tint)
		if box.has_point(map.pointer) or pt.distance_to(map.pointer)<14.:
			map.draw_rect(box,tint,false,1.)
			var note: String = f.area if district else ROLES[f.role]+"   /   "+f.area
			if f.hq in map.rings() or map.observer:
				note += "   /   Right click to "+("fly" if map.observer else "travel")
			map.selected = [f.name,note]
