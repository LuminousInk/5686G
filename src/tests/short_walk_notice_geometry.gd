extends SceneTree
# Pure short touch HUD notice geometry contract, using current runtime font.
# No owner asset, save, world, or input event is needed.
const HUD = preload("res://gameplay/hud.gd")
const Layout = preload("res://gameplay/thumbs_portrait_layout.gd")
const REPORT := "Randy reports: gate changes 6:40 / star mark."
const SHORT := "Target down   +20 XP"
var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS ",label)
	else:
		failed += 1
		print("FAIL ",label)


# Existing native walk controls, including the real optional Bell layout.
static func controls(size: Vector2, bell: bool) -> Array[Rect2]:
	var u := size.y/720.
	var rows := [["fire","FIRE",165,265,66],["aim","AIM",315,215,46],
		["R","LOAD",325,325,40],["swap","GUN",430,215,38],["Space","JUMP",70,390,40],
		["E","USE",230,405,46],["Escape","MENU",70,-62,38],["Tab","TX77",165,-62,38],
		["I","PAD",450,-62,38],["B","BUILD",260,-62,38],["H","EAT",355,-62,38]]
	if bell:
		rows.append(["V","BELL",-1,-70,50])
	var pads := []
	for row in rows:
		var at := Vector2(size.x-float(row[2])*u if row[2]>=0 else size.x*.5,
			size.y-float(row[3])*u if row[3]>=0 else -float(row[3])*u)
		pads.append({"id":row[0],"text":row[1],"at":at,"r":float(row[4])*u})
	Layout.apply(pads,size,"walk")
	var hits: Array[Rect2] = []
	for pad in pads:
		var r: float = pad.r*1.18
		hits.append(Rect2(pad.at-Vector2.ONE*r,Vector2.ONE*r*2.))
	return hits


static func legacy_footprint(size: Vector2, text: String, face: Font) -> Rect2:
	var wide := minf(420.,size.x-28.)
	var glyph := 0.
	for line in text.split("\n"):
		glyph = maxf(glyph,minf(wide,face.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x))
	return Rect2(14.,24.,glyph,face.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,wide,15).y).grow(7.)


static func clear(rect: Rect2, size: Vector2, text: String, face: Font, hits: Array[Rect2]) -> bool:
	if not rect.has_area():
		return false
	var footprint := rect.grow(7.)
	var tall := ceilf(face.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,rect.size.x,15).y)
	return rect.size.y>=tall and Rect2(0.,0.,size.x,70.).encloses(footprint) \
		and not hits.any(func(hit: Rect2):return hit.intersects(footprint))


func run() -> void:
	var version := Engine.get_version_info()
	check(version.major==4 and version.minor==6 and version.patch==3,"Godot 4.6.3")
	var face := HudArt.font()
	if not face:
		check(false,"actual runtime font resolves")
		quit(1)
		return
	for size in [Vector2(480,320),Vector2(640,360),Vector2(760,429)]:
		for bell in [false,true]:
			var hits := controls(size,bell)
			var old := legacy_footprint(size,REPORT,face)
			var overlap: bool = hits.any(func(hit: Rect2):return hit.intersects(old))
			var rect := HUD.short_walk_notice_rect(size,REPORT,15,face,hits)
			if size==Vector2(480,320) and not bell:
				check(overlap,"actual observed old Randy report overlaps controls")
			check(clear(rect,size,REPORT,face,hits) if overlap else not rect.has_area(),
				"full Randy notice clear or already clear "+str(size)+" bell="+str(bell)+" "+str(rect))
			var short_old := legacy_footprint(size,SHORT,face)
			if not hits.any(func(hit: Rect2):return hit.intersects(short_old)):
				check(not HUD.short_walk_notice_rect(size,SHORT,15,face,hits).has_area(),"already-clear short notice unchanged "+str(size)+" bell="+str(bell))
	for size in [Vector2(320,568),Vector2(960,540),Vector2(1280,853),Vector2(1920,1080)]:
		var hits: Array[Rect2] = [Rect2(200,0,300,70)]
		check(not HUD.short_walk_notice_rect(size,REPORT,15,face,hits).has_area(),"other viewport unchanged "+str(size))
	var blocked: Array[Rect2] = [Rect2(80,0,400,70)]
	check(not HUD.short_walk_notice_rect(Vector2(480,320),REPORT,15,face,blocked).has_area(),"no safe full-text strip retains original fallback")
	print("SHORT_NOTICE_GEOMETRY passed=%d failed=%d font=%s" % [passed,failed,face.get_font_name()])
	quit(1 if failed>0 else 0)
