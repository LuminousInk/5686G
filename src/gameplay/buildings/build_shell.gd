class_name BuildShell
extends BuildKit

# Walls, openings and roofs. A wall runs along X with its foot at the origin and its face towards +Z; push() stands it elsewhere.
# Openings are [left, bottom, right, top] in the wall's own metres, measured from its middle.

# What is left of a wall once the openings are cut: rows of [middle, bottom, width, height].
static func pieces(w: float, h: float, holes: Array) -> Array:
	var edges := [-w*.5,w*.5]
	for hole in holes:
		for x: float in [hole[0],hole[2]]:
			if absf(x)<w*.5 and not edges.has(x):
				edges.append(x)
	edges.sort()
	var rows := []
	for i in edges.size()-1:
		var mid: float = (edges[i]+edges[i+1])*.5
		var wide: float = edges[i+1]-edges[i]
		var foot := 0.0
		var cuts := holes.filter(func(hole): return hole[0]<mid and hole[2]>mid)
		cuts.sort_custom(func(a,b): return a[1]<b[1])
		for hole in cuts+[[0,h,0,h]]:
			if hole[1]>foot+.01:
				rows.append([mid,foot,wide,minf(hole[1],h)-foot])
			foot = maxf(foot,hole[3])
	return rows


func stop(w: float, h: float, holes: Array, thick := .16, z := 0.0) -> void:
	for row in pieces(w,h,holes):
		solid(row[0],row[1],z,row[2],row[3],thick)


# Brick, stone or plaster, all of a piece.
func masonry(fin: String, w: float, h: float, holes := [], thick := .26) -> void:
	for row in pieces(w,h,holes):
		box(fin,row[0],row[1],0,row[2],row[3],thick)
	stop(w,h,holes,thick)
	for hole in holes:
		# Lintel over, sill under.
		box("tie" if fin=="brick" else fin,(hole[0]+hole[2])*.5,hole[3]-.02,0,hole[2]-hole[0]+.3,.2,thick+.05)
		if hole[1]>.2:
			box("slab",(hole[0]+hole[2])*.5,hole[1]-.07,.03,hole[2]-hole[0]+.16,.09,thick+.1)


# Separate corrugated sheets, lapped, no two quite level.
func tin(fin: String, w: float, h: float, holes := [], other := "") -> void:
	var count := maxi(1,roundi(w/.86))
	var step := w/count
	for i in count:
		var x := -w*.5+step*i
		var tone := other if other and dice.randf()<.3 else fin
		for row in pieces(step,h,holes.map(func(o): return [o[0]-x-step*.5,o[1],o[2]-x-step*.5,o[3]])):
			sheet(tone,Vector3(x+step*.5+row[0]-row[2]*.5-.03,row[1]-(.03 if row[1]<.05 else 0.0),.01*(i%2)),Vector3(row[2]+.06,0,0),Vector3(0,row[3]+(roll(-.05,.05) if row[1]+row[3]>h-.05 else 0.0),0))
	stop(w,h,holes,.12)


# Boards, standing or lying.
func boards(fin: String, w: float, h: float, holes := [], lying := false, other := "", wide := .19) -> void:
	var run := h if lying else w
	var count := maxi(1,roundi(run/wide))
	var step := run/count
	for i in count:
		var tone := other if other and dice.randf()<.25 else fin
		var mid := step*(i+.5)
		if lying:
			for row in pieces(w,1,holes.filter(func(o): return o[1]<mid and o[3]>mid).map(func(o): return [o[0],0,o[2],1])):
				box(tone,row[0],step*i,.012*(i%2),row[2],step-.008,.03)
		else:
			for row in pieces(step,h,holes.map(func(o): return [o[0]+w*.5-mid,o[1],o[2]+w*.5-mid,o[3]])):
				var top := roll(-.03,.03) if row[1]+row[3]>h-.05 else 0.0
				box(tone,mid-w*.5+row[0],row[1],.008*(i%2),row[2]-.008,row[3]+top,.028)
	stop(w,h,holes,.1)


# Posts, plates and rails behind a sheeted wall.
func frame(fin: String, w: float, h: float, holes := [], bay := 1.6, wide := .1) -> void:
	var count := maxi(1,roundi(w/bay))
	for i in count+1:
		var x := -w*.5+w*i/count
		if not holes.any(func(o): return o[0]<x-.02 and o[2]>x+.02 and o[1]<.1):
			box(fin,x,0,-wide*.5-.03,wide,h,wide)
	for y: float in [h-wide,h*.5]:
		for row in pieces(w,1,holes.filter(func(o): return o[1]<y+.05 and o[3]>y).map(func(o): return [o[0],0,o[2],1])):
			box(fin,row[0],y,-wide*.5-.03,row[2],wide,wide*.8)


func window(x: float, y: float, w: float, h: float, fin := "wood", panes := 2, z := 0.0, lit := false) -> void:
	for side: float in [-.5,.5]:
		box(fin,x+side*w,y,z,.07,h,.14)
	box(fin,x,y+h-.03,z,w+.14,.08,.16)
	box(fin,x,y-.06,z+.03,w+.2,.06,.2)
	for i in panes-1:
		box(fin,x-w*.5+w*(i+1)/panes,y,z,.03,h,.05)
	box(fin,x,y+h*.5,z,w,.03,.05)
	leaf("glow" if lit else "glass",[Vector3(x-w*.5,y,z),Vector3(x+w*.5,y,z),Vector3(x+w*.5,y+h,z),Vector3(x-w*.5,y+h,z)])


# Frame and a leaf standing open by so many degrees.
func door(x: float, w: float, h: float, fin := "wood", open := 70.0, z := 0.0, y := 0.0) -> void:
	for side: float in [-.5,.5]:
		box(fin,x+side*(w+.08),y,z,.09,h+.05,.18)
	box(fin,x,y+h,z,w+.24,.1,.18)
	push(x-w*.5,y,z,-open)
	box(fin,w*.5,.04,0,w-.04,h-.07,.05)
	for up: float in [.25,h*.5,h-.35]:
		box(fin,w*.5,up,.03,w-.1,.12,.03)
	tube("iron",Vector3(w-.12,h*.47,.05),Vector3(w-.12,h*.47+.16,.05),.014,-1,6)
	pop()


func pad(w: float, d: float, high := .1, x := 0.0, z := 0.0, fin := "slab") -> void:
	box(fin,x,-.08,z,w,high+.08,d)
	solid(x,-.08,z,w,high+.08,d)


# A sheeted slope from its low front-left corner. Rises by `rise` towards -Z. Rafters, purlins, a gutter on the low edge.
func slope(fin: String, w: float, d: float, y: float, rise: float, other := "", timber := "wood", gutter := true) -> void:
	var fall := Vector3(0,rise,-d)
	var count := maxi(1,roundi(w/.86))
	for i in count:
		var tone := other if other and dice.randf()<.3 else fin
		var slip := roll(-.06,.06)
		sheet(tone,Vector3(-w*.5+w*i/count-.03,y+.012*(i%2),d*.5+slip),Vector3(w/count+.06,0,0),fall)
	var bays := maxi(1,roundi(w/1.5))
	for i in bays+1:
		var x := -w*.5+.12+(w-.24)*i/bays
		beam(timber,Vector3(x,y-.13,d*.5-.05),Vector3(x,y-.13+rise,-d*.5+.05),.12,.07)
	for i in maxi(2,roundi(d/1.1)+1):
		var t := float(i)/maxi(1,roundi(d/1.1))
		box(timber,0,y-.075+rise*t,d*.5-.06-(d-.12)*t,w-.08,.05,.07)
	if gutter:
		tube("zinc",Vector3(-w*.5,y-.05,d*.5+.09),Vector3(w*.5,y-.09,d*.5+.09),.06,-1,8)
		tube("zinc",Vector3(w*.5-.1,y-.1,d*.5+.09),Vector3(w*.5-.1,.1,d*.5+.02),.04,-1,8)
	solids.append([pose*Transform3D(Basis(Vector3.RIGHT,atan2(rise,d)),Vector3(0,y+rise*.5-.04,0)),Vector3(w,.12,Vector2(d,rise).length())])


# Two slopes, ridge along X, with closed gable ends when a wall finish is given.
func gable(fin: String, w: float, d: float, y: float, rise: float, ends := "", timber := "wood", other := "", over := .3) -> void:
	for turn: float in [0.0,180.0]:
		push(0,0,0,turn)
		push(0,0,d*.25+over*.5)
		var drop := rise*over/(d*.5)
		slope(fin,w+over*2,d*.5+over,y-drop,rise+drop,other,timber,turn==0)
		pop()
		pop()
	box(fin if fin!="clay" else "clay",0,y+rise-.01,0,w+over*2,.05,.24)
	if ends:
		for side: float in [-1.0,1.0]:
			var x := side*(w*.5-.03)
			var row := [Vector3(x,y,d*.5),Vector3(x,y,-d*.5),Vector3(x,y+rise-.04,0)]
			if side<0:
				row = [row[1],row[0],row[2]]
			leaf(ends,row)


# Four walls round a floor, front open to +Z by its holes. Kind is tin, boards, lying or a masonry finish.
func room(kind: String, fin: String, w: float, d: float, h: float, front := [], sides := [], back := [], other := "", bones := "wood") -> void:
	for row in [[0,0,d*.5,0,w,front],[w*.5,0,0,90,d,sides],[-w*.5,0,0,-90,d,sides],[0,0,-d*.5,180,w,back]]:
		push(row[0],row[1],row[2],row[3])
		match kind:
			"tin":
				tin(fin,row[4],h,row[5],other)
				frame(bones,row[4],h,row[5])
			"boards","lying":
				boards(fin,row[4],h,row[5],kind=="lying",other)
				frame(bones,row[4],h,row[5])
			_: masonry(fin,row[4]-(.26 if row[3] in [90,-90] else -.26),h,row[5])
		pop()


# An arched roof or tunnel along X, sheeted in rings.
func vault(fin: String, w: float, d: float, y: float, high: float, sides := 12, ribs := "") -> void:
	var count := maxi(1,roundi(w/.9))
	for i in sides:
		var a := PI*i/sides
		var b := PI*(i+1)/sides
		var from := Vector3(-w*.5,y+sin(a)*high,cos(a)*d*.5)
		var to := Vector3(-w*.5,y+sin(b)*high,cos(b)*d*.5)
		if fin=="glass":
			leaf("glass",[from,from+Vector3.RIGHT*w,to+Vector3.RIGHT*w,to])
		else:
			for n in count:
				sheet(fin,from+Vector3.RIGHT*w*n/count,Vector3.RIGHT*(w/count+.02),(to-from)*1.03)
		if ribs:
			for n in count+1:
				beam(ribs,from+Vector3.RIGHT*w*n/count,to+Vector3.RIGHT*w*n/count,.06)
			if i>0:
				beam(ribs,from,from+Vector3.RIGHT*w,.04)
	for side: float in [-.47,.47]:
		solid(0,y,side*d,w,high*.6,.14)
	solid(0,y+high*.8,0,w,high*.2,d*.6)
