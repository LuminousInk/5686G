extends Control

# TX-77. Layout uses viewport coordinates. Perspective belongs to the metal,
# never the text or its interaction box.
const Prefs = preload("res://first_watch/ui/preferences.gd")
const LABEL = preload("res://first_watch/art/barlow-condensed-700.ttf")
const BODY = preload("res://first_watch/art/barlow-semi-condensed-500.ttf")
const TYPE = preload("res://first_watch/art/ibm-plex-mono-500.ttf")
const CRT = preload("res://first_watch/art/tomorrow-700.ttf")
const TITLE = preload("res://first_watch/art/anton-400.ttf")
const FE = preload("res://first_watch/art/enamel.webp")
const CHIP = preload("res://first_watch/art/abrasion.webp")
const RUST = preload("res://first_watch/art/bloom.webp")
const WEAR = preload("res://first_watch/art/wear.png")
const KEY = preload("res://first_watch/art/resin.webp")
const RED = preload("res://first_watch/art/red.webp")
const DARK = preload("res://first_watch/art/down.webp")
const VENT = preload("res://first_watch/art/vent.webp")
const SCREW = preload("res://first_watch/art/screw.webp")
const BLACK := Color("090907")
const IVORY := Color("fff3cc")
const BONE := Color("f3efde")
const BRASS := Color("ffcb72")
const RIM := Color("f6deb761")
const SHADOW := Color("0808059c")
const ALERT := Color("ffb370")
const PLATE := Color("312f29")

var lime := Color("82fa63")
var dim := Color("add5a1")
var gold := Color("f0d18c")
var screen := Color("171719")
var contrast := false
var styles := {}


func palette() -> void:
	contrast = bool(Prefs.options.contrast)
	lime = Color("fff878") if contrast else Color("82fa63")
	dim = Color("f0f0e6") if contrast else Color("b1d6a2")
	gold = Color("ffed8c") if contrast else Color("f2cf82")
	screen = Color("040404") if contrast else Color("171719")


func box(r: Rect2, color: Color, radius := 3, border := Color.TRANSPARENT, width := 0) -> void:
	if r.size.x <= 0 or r.size.y <= 0:
		return
	if radius == 0 and width == 0:
		draw_rect(r, color)
		return
	var name_id := [color,radius,border,width]
	if not styles.has(name_id):
		var s := StyleBoxFlat.new()
		s.bg_color = color
		s.set_corner_radius_all(radius)
		s.border_color = border
		s.set_border_width_all(width)
		s.corner_detail = clampi(radius / 2, 2, 12)
		styles[name_id] = s
	draw_style_box(styles[name_id], r)


func ramp(r: Rect2, first: Color, end: Color, horizontal := false) -> void:
	if first.a==0:
		first = Color(end,0)
	if end.a==0:
		end = Color(first,0)
	var points := PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)])
	var colors := PackedColorArray([first,end,end,first] if horizontal else [first,first,end,end])
	draw_polygon(points, colors)


func fit(t: Texture2D, r: Rect2, bias := Vector2(.5,.5), mod := Color.WHITE) -> void:
	var span := t.get_size()
	var cut := r.size * minf(span.x/r.size.x,span.y/r.size.y)
	draw_texture_rect_region(t, r, Rect2((span-cut)*bias,cut),mod)


func bolt(c: Vector2, diameter := 15.0, rust := false) -> void:
	if rust and not contrast:
		draw_texture_rect(RUST,Rect2(c-Vector2(1.8,1.75)*diameter, Vector2(3.6,4.5)*diameter),false)
	draw_circle(c+Vector2.DOWN, diameter*.54, RIM,true,-1,true)
	draw_circle(c-Vector2.DOWN, diameter*.54, SHADOW,true,-1,true)
	draw_texture_rect(SCREW, Rect2(c-Vector2.ONE*diameter*.5,Vector2.ONE*diameter),false)


func casework(r: Rect2, screws := true) -> void:
	box(r.grow(3), BLACK, 7)
	if contrast:
		box(r,Color("2c2b26"),4,RIM,2)
	else:
		fit(FE,r)
		ramp(r,Color("fffbe712"),Color("0a0a0a80"))
		ramp(r,Color.TRANSPARENT,Color("00060a45"),true)
		draw_texture_rect(CHIP,r,false)
		box(r,Color.TRANSPARENT,4,RIM,1)
		box(r.grow(-2),Color.TRANSPARENT,3,Color("00000054"),2)
	if screws:
		for x in [r.position.x+14,r.end.x-14]:
			for y in [r.position.y+14,r.end.y-14]:
				bolt(Vector2(x,y),15,true)


func bevel(r: Rect2, radius := 8) -> void:
	box(Rect2(r.position + Vector2.DOWN*2,r.size).grow(4),RIM,radius+6)
	box(Rect2(r.position - Vector2.DOWN*2,r.size).grow(4),SHADOW,radius+5)
	box(r.grow(3),BLACK,radius+3)
	box(r.grow(1),Color("363429"),radius+1)


func glass(r: Rect2, radius := 16) -> void:
	bevel(r,radius)
	box(r,screen,radius)
	if not contrast:
		ramp(r.grow(-radius*.36),Color("afaacf0b"),Color("04030a24"))
		box(r.grow(-1),Color.TRANSPARENT,radius,Color("06050649"),5)
		box(r.grow(-1),Color.TRANSPARENT,radius,Color("090807c2"),2)


func scan(r: Rect2, alpha := .065) -> void:
	if contrast:
		return
	for y in range(roundi(r.position.y),roundi(r.end.y),3):
		draw_rect(Rect2(r.position.x,y,r.size.x,1),Color(0.0,.03,.02,alpha))


func relief(r: Rect2, pushed: bool, bright: bool, texture: Texture2D = KEY) -> Rect2:
	# An 80 ms return spring moves only this painted cap.
	box(Rect2(r.position+Vector2(0,2),r.size).grow(3),RIM,6)
	box(Rect2(r.position-Vector2(0,1),r.size).grow(3),BLACK,6)
	box(r.grow(2),BLACK,5)
	var d := 2 if pushed and not Prefs.options.motion else 0
	var face := Rect2(r.position+Vector2(0,d),r.size-Vector2(0,1))
	if contrast:
		box(face,Color("35362b") if bright else Color("191a17"),3)
	else:
		var st := face.size * 1.06
		var at := Vector2(fposmod(face.position.x,310.),fposmod(r.position.y*2.1,720.))
		draw_texture_rect_region(texture,face,Rect2(at,st.min(texture.get_size()-at)),
			Color("fffbee") if bright else Color("c6c2c1"))
		ramp(face,Color("ffffd420") if not pushed else SHADOW,Color("13120d49"))
		draw_rect(Rect2(face.position.x,face.end.y-4,face.size.x,4),Color("18120e5b"))
	box(face,Color.TRANSPARENT,3,gold if bright else RIM,2 if bright else 1)
	return face


func type_size(face: Font, words: String, px: int) -> Vector2:
	return face.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px)


func ink(r: Rect2, words: String, face: Font, px: int, color: Color, align := 0, shade := false) -> void:
	if r.size.x<=0 or not words:
		return
	var h := px
	while h>12 and type_size(face,words,h).x > r.size.x+.5:
		h -= 1
	var at := Vector2(r.position.x,r.get_center().y + (face.get_ascent(h)-face.get_descent(h))*.5).round()
	if shade:
		draw_string(face,at+Vector2(0,2),words,align,r.size.x,h,Color("080604df"))
	draw_string(face,at,words,align,r.size.x,h,color)


func paragraph(r: Rect2, words: String, face: Font, px: int, color: Color, leading := 1.19) -> float:
	var y := r.position.y
	for block in words.split("\n"):
		var line := ""
		for word in block.split(" ",false):
			var next := line + (" " if line else "") + word
			if line and type_size(face,next,px).x > r.size.x:
				ink(Rect2(r.position.x,y,r.size.x,px*leading),line,face,px,color)
				y += px*leading
				line = word
			else:
				line = next
		ink(Rect2(r.position.x,y,r.size.x,px*leading),line,face,px,color)
		y += px*leading
	return y


func star(at: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for j in 10:
		points.append(at + Vector2.UP.rotated(j*PI*.2)*radius*(.43 if j%2 else 1.0))
	draw_colored_polygon(points, color)


func counter(at: Vector2, digits: String, w := 21.0, h := 32.0) -> void:
	var outside := Rect2(at,Vector2(w*digits.length(),h))
	bevel(outside,2)
	for i in digits.length():
		var r := Rect2(at+Vector2(i*w,0),Vector2(w,h))
		draw_rect(r,Color("1e1b19"))
		ramp(r,Color("ffffff00"),Color("e0dac119"))
		ink(r,digits[i],TYPE,int(h*.8),BONE,1,true)
		draw_line(r.position,Vector2(r.position.x,r.end.y),BLACK,2)
		draw_rect(Rect2(r.position.x,r.get_center().y,r.size.x,1),SHADOW)
