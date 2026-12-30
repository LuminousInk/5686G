extends RefCounted

# Shared by the wrist glass and the cloth on the pole.
const SCHEMES := [
	["Oxide",Color("a13e32"),Color("253943"),Color("ffedbd")],
	["Navy",Color("254a65"),Color("122b41"),Color("ffcc64")],
	["Prairie",Color("565b37"),Color("293b36"),Color("f5e5b2")],
	["Caliche",Color("d4b37c"),Color("fae2ae"),Color("773129")],
	["Coal",Color("242628"),Color("473633"),Color("f49347")],
	["River",Color("146166"),Color("153d48"),Color("dcffde")]
]
const SIGNS := ["Lone star","Longhorn","Rising sun","Switch rails","Compass"]
const CUTS := ["Solid","Bicolor","Chevron","Canton"]


static func paint(c: CanvasItem, r: Rect2, p: Dictionary) -> void:
	var palette: Array = SCHEMES[p.flag]
	var cloth: Color = palette[1]
	var shade: Color = palette[2]
	var symbol: Color = palette[3]
	var v := r.size
	var offset := r.get_center()
	var radius := r.size.y*.35
	c.draw_rect(r,cloth)
	match p.pattern:
		1: c.draw_rect(Rect2(r.position+Vector2(0,v.y*.5),Vector2(v.x,v.y*.5)),shade)
		2:
			c.draw_colored_polygon([r.position,r.position+Vector2(v.x*.69,v.y*.5),
				r.position+Vector2(0,v.y)],shade)
			offset.x -= v.x*.195
			radius *= .87
		3:
			c.draw_rect(Rect2(r.position,Vector2(v.x*.415,v.y)),shade)
			c.draw_rect(Rect2(r.position+Vector2(v.x*.415,v.y*.6),Vector2(v.x*.585,v.y*.4)),symbol)
			offset.x -= v.x*.2925
			radius *= .68
	mark(c,offset,radius,symbol,p.mark)
	c.draw_line(r.position+Vector2(4,3),r.position+Vector2(4,v.y-3),Color("ffffff3b"),2)


static func mark(c: CanvasItem, at: Vector2, s: float, col: Color, id: int) -> void:
	var pts := PackedVector2Array()
	match id:
		0,4:
			var n := 10 if id==0 else 16
			for i in n:
				var dist := .39 if i%2 else (.67 if n==16 and i%4 else 1.)
				pts.append(at+Vector2.UP.rotated(i*TAU/n)*s*dist)
			c.draw_colored_polygon(pts,col)
		1:
			for sign_x in [-1.,1.]:
				var side := PackedVector2Array()
				for p in [Vector2(-.05,.51),Vector2(.07,.71),Vector2(.22,.69),
					Vector2(.33,.09),Vector2(.7,-.08),Vector2(1.22,-.54),Vector2(1.23,-.85),
					Vector2(.99,-.54),Vector2(.57,-.33),Vector2(.21,-.3),Vector2(0,-.36)]:
					side.append(at+Vector2(p.x*sign_x,p.y)*s)
				c.draw_colored_polygon(side,col)
		2:
			for i in 31:
				pts.append(at+Vector2(-1,0).rotated(i*PI/30)*s*.58)
			c.draw_colored_polygon(pts,col)
			for i in 7:
				var d := Vector2.LEFT.rotated((i+.5)*PI/7)
				c.draw_line(at+d*s*.68,at+d*s*.99,col,s*.09,true)
			for j in 3:
				var span := s*(.92-j*.19)
				c.draw_rect(Rect2(at+Vector2(-span,s*(.08+.2*j)),Vector2(2*span,.11*s)),col)
		3:
			for x in [-1.,1.]:
				c.draw_line(at+Vector2(.62*x,.88)*s,at+Vector2(.22*x,-.88)*s,col,s*.16,true)
			for j in 4:
				var span := s*(.97-.142*j)
				c.draw_rect(Rect2(at+Vector2(-span,s*(.53-.397*j)),Vector2(2*span,s*.115)),col)
