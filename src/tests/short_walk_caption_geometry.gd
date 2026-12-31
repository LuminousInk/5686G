extends SceneTree

# Pure measured-font layout contract for the actual short-landscape caption
# helper. No world, save, input, asset or damage event is fabricated here.
const Layout = preload("res://gameplay/thumbs_portrait_layout.gd")
const WIRE := "Deacon Shaw: Gate's shut. That's the good news."
const COMBAT := "Deacon: That's the gate gun! That's YOUR gun, boss!"
const LONG := "Randy: I have put the gate gun and a generator out front. I would wire them, but one of my hands is a blowtorch."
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


static func controls(size: Vector2, wire: bool, face: Font) -> Array[Rect2]:
	var u := size.y/720.
	var specs := [["fire","FIRE",165,265,66],["aim","AIM",315,215,46],
		["R","LOAD",325,325,40],["swap","GUN",430,215,38],["Space","JUMP",70,390,40],
		["Escape","MENU",70,-62,38],["Tab","TX77",165,-62,38],["I","PAD",450,-62,38],
		["B","BUILD",260,-62,38],["H","EAT",355,-62,38]]
	if wire:
		specs.append(["E","USE",230,405,46])
		specs.append(["V","BELL",-1,-70,50])
	var pads := []
	for row in specs:
		var at := Vector2(size.x-float(row[2])*u if row[2]>=0 else size.x*.5,
			size.y-float(row[3])*u if row[3]>=0 else -float(row[3])*u)
		pads.append({"id":row[0],"text":row[1],"at":at,"r":float(row[4])*u})
	Layout.apply(pads,size,"walk")
	var blocked: Array[Rect2] = []
	for pad in pads:
		var r: float = pad.r*1.18
		blocked.append(Rect2(pad.at-Vector2.ONE*r,Vector2.ONE*r*2.))
	var stick_at := Layout.stick_center(size)
	var stick_radius := Layout.stick_radius(size)
	blocked.append(Rect2(stick_at-Vector2.ONE*stick_radius,Vector2.ONE*stick_radius*2.))
	# Mirrors the current compact HUD geometry, rather than visual guesses.
	var edge := 14.
	var w := roundf(minf(256.,(size.x-edge*2.-20.)*.5))
	var y := roundf(size.y-edge-84.)
	blocked.append(Rect2(edge,y,w,84.))
	blocked.append(Rect2(size.x-edge-w,y,w,84.))
	blocked.append(label_rect(face,Vector2(edge,y-26.),w,14,"Eat 37"))
	blocked.append(label_rect(face,Vector2(size.x-edge-w,y-26.),w-4.,14,"Rattler"))
	if wire:
		var wide := minf(620.,size.x-edge*2.)
		blocked.append(label_rect(face,Vector2((size.x-wide)*.5,size.y*.6),wide,15,"Wire up the gate gun"))
	else:
		blocked.append(label_rect(face,Vector2(edge,24.),minf(420.,size.x-edge*2.),15,"Target down   +20 XP"))
		# The actual reviewed combat frame includes an upward damage arc.
		var mid := (size*.5).floor()
		var reach := minf(size.x,size.y)*.23
		var way := -PI/2.
		var arc := Rect2(mid+Vector2.from_angle(way-.3375)*reach,Vector2.ZERO)
		for i in 9:
			arc = arc.expand(mid+Vector2.from_angle(way+(i-4.5)*.075+.08)*reach)
		blocked.append(arc.grow(6.))
	return blocked


static func label_rect(face: Font, at: Vector2, width: float, points: int, text: String) -> Rect2:
	return Rect2(at.round(),Vector2(width,face.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_CENTER,width,points).y))


static func legacy_rect(size: Vector2, face: Font, text: String, points: int) -> Rect2:
	var wide := size.x*.5
	var tall := face.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_CENTER,wide,points).y
	return Rect2((size.x-wide)*.5,size.y*.8-tall,wide,tall)


static func clear(rect: Rect2, size: Vector2, text: String, points: int, face: Font, blocked: Array[Rect2]) -> bool:
	if not rect.has_area():
		return false
	var footprint := rect.grow(6.)
	var height := ceilf(face.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,points).y)
	return rect.size.y>=height and Rect2(Vector2.ZERO,Vector2(size.x,size.y*.46)).encloses(footprint) \
		and not blocked.any(func(hit: Rect2):return hit.intersects(footprint))


func run() -> void:
	var version := Engine.get_version_info()
	check(version.major==4 and version.minor==6 and version.patch==3,"Godot 4.6.3")
	var face := HudArt.font()
	if not face:
		check(false,"actual runtime font resolves")
		quit(1)
		return
	for size in [Vector2(480,320),Vector2(640,360),Vector2(760,429)]:
		var points := roundi(20*clampf(size.y/720.,.8,3.))
		for wire in [true,false]:
			var text := WIRE if wire else COMBAT
			var blocked := controls(size,wire,face)
			var old := legacy_rect(size,face,text,points)
			var rect := News.compact_caption_rect(size,text,points,face,blocked)
			if size==Vector2(480,320):
				check(blocked.any(func(hit: Rect2):return hit.intersects(old.grow(6.))),"observed old overlap "+str(wire))
			check(clear(rect,size,text,points,face,blocked),"full caption clear "+str(size)+" "+str(wire)+" "+str(rect))
		var long_blocked := controls(size,true,face)
		var long_rect := News.compact_caption_rect(size,LONG,points,face,long_blocked)
		check(not long_rect.has_area() or clear(long_rect,size,LONG,points,face,long_blocked),"long full line fits or unchanged fallback "+str(size))
	for size in [Vector2(320,568),Vector2(960,540),Vector2(1280,853),Vector2(1920,1080)]:
		var empty: Array[Rect2] = []
		check(not News.compact_caption_rect(size,WIRE,16,face,empty).has_area(),"other viewport unchanged "+str(size))
	var all_blocked: Array[Rect2] = [Rect2(0,0,480,320)]
	check(not News.compact_caption_rect(Vector2(480,320),WIRE,16,face,all_blocked).has_area(),"no safe space preserves original caption fallback")
	print("SHORT_CAPTION_GEOMETRY passed=%d failed=%d font=%s" % [passed,failed,face.get_font_name()])
	quit(1 if failed>0 else 0)
