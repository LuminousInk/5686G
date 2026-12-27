extends RefCounted

# The atlas holds the projection and travel rules. This layer supplies labels only.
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
var data: Array = []
var boxes: Dictionary = {}


func button(size: Vector2) -> Rect2:
	return Rect2(size.x-216.,size.y-77.,175.,36.)


func control(map) -> void:
	var box := button(map.size)
	var hot := box.has_point(map.pointer)
	map.draw_rect(box,Color("534128") if hot or active else Color("213030"))
	map.draw_rect(box,map.GOLD if active or hot else Color("796845"),false,1.)
	map.label(box.position+Vector2(15,23),"F    "+("Show places" if active else "Show factions"),map.GOLD,15)


func hit(pt: Vector2) -> String:
	for id: String in boxes:
		if boxes[id].has_point(pt):
			return id
	return ""


func badge(map,pt: Vector2,f: Dictionary,tint: Color) -> void:
	map.draw_circle(pt,11.,map.INK,true,-1.,true)
	if f.role=="home":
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
	var offset: Vector2 = OFFSETS[f.hq]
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
	for f: Dictionary in data:
		if not map.world.sectors.catalog.has(f.hq):
			continue
		var pt: Vector2 = map.marker(f.hq)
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
			var note: String = ROLES[f.role]+"   /   "+f.area
			if f.hq in map.rings():
				note += "   /   Right click to "+("fly" if map.observer else "travel")
			map.selected = [f.name,note]
