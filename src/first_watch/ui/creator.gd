extends "res://first_watch/ui/enrollment.gd"


func _draw() -> void:
	if not draft:
		return
	if compact_layout:
		_compact_creator()
		return
	panel_frame()
	var p := page_box.position+Vector2(38,110)
	match page:
		0: _appearance(p)
		1: _jobs(p)
		2: _group(p)
		3: _deputies(p)
		4: _review(p)
	bottom()


func _subject(r: Rect2) -> void:
	glass(r)
	var viewer := r.grow_individual(-11,-12,-11,-63)
	frame = viewer
	var res := Vector2i((viewer.size*1.32).round())
	if face.size!=res:
		face.size = res
	for i in 17:
		var y := viewer.position.y+viewer.size.y*(i+1)/18.
		for side in [-1,1]:
			var x: float = viewer.get_center().x+side*(viewer.size.x*.5-2)
			draw_line(Vector2(x,y),Vector2(x-side*(13 if i%4==0 else 6),y),Color("96825990"))
	draw_texture_rect(face.get_texture(),viewer,false)
	scan(viewer,.033)
	var origin := r.position+Vector2(15,r.size.y-53)
	for i in 3:
		var id: String = ["turn_left","zoom","turn_right"][i]
		var w := r.size.x-146
		var x: float = [0.,58.,70.+w][i]
		var key := Rect2(origin+Vector2(x,0),Vector2(w if i==1 else 46.,38))
		target(id,key.grow(4),false)
		key = relief(key,push(id),cursor==id)
		ink(key,["<","FULL BODY" if near_view else "PORTRAIT",">"][i],LABEL,21,gold,1,true)


func _head(r: Rect2, title: String) -> void:
	ink(Rect2(r.position,Vector2(r.size.x,38)),title.to_upper(),CRT,22,lime)
	draw_rect(Rect2(r.position+Vector2(0,45),Vector2(r.size.x,2)),Color(lime,.68))


func _name(r: Rect2, id: String, label: String) -> void:
	target(id,r)
	var sel := cursor==id
	if sel:
		box(r,Color(lime,.09))
	ink(r.grow_individual(-11,0,-80,0),label+"   "+draft[id],BODY,26,IVORY if sel else BONE)
	var key := relief(Rect2(r.end-Vector2(77,r.size.y*.5+18),Vector2(72,36)),push(id),sel)
	ink(key,"EDIT",LABEL,20,gold,1,true)


func _selector(r: Rect2, id: String, short := false) -> void:
	var value := int(draft[id])
	var sel := cursor.trim_prefix("+").trim_prefix("-")==id
	if sel:
		box(r,Color(lime,.09))
		box(Rect2(r.position+Vector2(0,8),Vector2(4,r.size.y-16)),lime,0)
	var heading: String = INFO[id][0] if id!="flag" else "Palette"
	var word: String = INFO[id][1][value] if id!="flag" else Flag.SCHEMES[value][0]
	var span := 89. if short else 196.
	ink(Rect2(r.position+Vector2(11,0),Vector2(span-15,r.size.y)),heading,BODY,21 if short else 25,dim if not sel else lime)
	for side in ["-","+"]:
		var x := span+3 if side=="-" else r.size.x-47
		var key := Rect2(r.position+Vector2(x,(r.size.y-37)*.5),Vector2(42,37))
		target(side+id,key.grow(4),false)
		key = relief(key,push(side+id),cursor==side+id)
		ink(key,"<" if side=="-" else ">",CRT,20,gold,1,true)
	var body := r.grow_individual(-span-57,0,-61,0)
	var colors := []
	match id:
		"skin": colors = ["f2b794","db9e78","c2805a","a06245","77462f","523729"]
		"tint": colors = Actor.TINT
		"dye": colors = Actor.DYES
	if colors:
		for i in colors.size():
			var sw := Rect2(body.position+Vector2(4+i*32,(body.size.y-27)*.5),Vector2(24,27))
			var key := "chip:%s:%d" % [id,i]
			target(key,sw.grow(4),false)
			box(sw.grow(2),Color(colors[i]),3,IVORY if i==value else BLACK,2)
			if i==value:
				draw_rect(Rect2(sw.position.x,sw.end.y+4,24,3),lime)
		body = body.grow_individual(-201,0,0,0)
	if id=="flag":
		box(Rect2(body.position+Vector2(4,12),Vector2(25,26)),Flag.SCHEMES[value][1],2,RIM,1)
		body = body.grow_individual(-29,0,0,0)
	ink(body,word,CRT,19 if short else 21,lime,1)
	target(id,r)


func _appearance(p: Vector2) -> void:
	_subject(Rect2(p,Vector2(422,448)))
	var pane := Rect2(p+Vector2(453,0),Vector2(700,448))
	glass(pane)
	var r := pane.grow(-22)
	_head(r,"New user   /   Personal record")
	_name(Rect2(r.position+Vector2(0,56),Vector2(r.size.x,51)),"name","Name")
	for i in FIELDS.size():
		var row := Rect2(r.position+Vector2(0,111+i*50),Vector2(r.size.x,49))
		_selector(row,FIELDS[i])


func _item(r: Rect2, id: String, title: String, selected: bool, aside := "", px := 25) -> void:
	target(id,r)
	if selected or cursor==id:
		box(r,Color(lime,.14 if selected else .05),3,Color(lime,.68) if cursor==id else Color.TRANSPARENT,1)
	if selected:
		draw_rect(Rect2(r.position+Vector2(0,6),Vector2(5,r.size.y-12)),lime)
	var title_box := r.grow_individual(-15,0,-14,0)
	if aside:
		var half := floorf(r.size.x*.37)
		title_box.size.x -= half
		ink(Rect2(title_box.end.x+3,r.position.y,half,r.size.y),aside,TYPE,16,IVORY if selected else dim,2)
	ink(title_box,title,BODY,px,lime if selected else BONE)


func _triptych(p: Vector2, title: String, viewer := true) -> Array:
	var left := Rect2(p,Vector2(383,448))
	var mid := Rect2(p+Vector2(412,0),Vector2(328,448))
	var right := Rect2(p+Vector2(769,0),Vector2(384,448))
	glass(left)
	glass(right)
	if viewer:
		_subject(mid)
	else:
		glass(mid)
	_head(left.grow(-20),title)
	return [left.grow(-19),mid.grow(-15),right.grow(-20)]


func _pair(r: Rect2, y: int, label: String, value: String) -> void:
	var row := Rect2(r.position+Vector2(0,y),Vector2(r.size.x,34))
	ink(Rect2(row.position,Vector2(102,34)),label,BODY,23,dim)
	ink(row.grow_individual(-105,0,0,0),value,CRT,21,lime,2)


func _jobs(p: Vector2) -> void:
	var cells := _triptych(p,"Starting class")
	var a: Rect2 = cells[0]
	var b: Rect2 = cells[2]
	for i in ConvoyState.JOBS.size():
		var row := Rect2(a.position+Vector2(0,64+i*66),Vector2(a.size.x,60))
		var job: Dictionary = ConvoyState.JOBS[i]
		_item(row,"job%d"%i,job.title,i==draft.job,job.gun)
	var job: Dictionary = ConvoyState.JOBS[draft.job]
	var weapon: Dictionary = weapons[draft.job]
	_head(b,job.title)
	_pair(b,63,"Weapon",weapon.name)
	_pair(b,103,"Armor",job.armor)
	_pair(b,143,"Damage",str(int(weapon.game_damage)+int(ConvoyState.bonuses(draft).get("damage",0))))
	_pair(b,183,"AP per shot",str(int(weapon.energy_cost)))
	draw_rect(Rect2(b.position+Vector2(0,236),Vector2(b.size.x,1)),Color(lime,.48))
	ink(Rect2(b.position+Vector2(0,250),Vector2(b.size.x,36)),"CLASS BONUS",TYPE,18,dim)
	paragraph(b.grow_individual(0,-298,0,0),job.effect,BODY,25,BONE)


func _group(p: Vector2) -> void:
	var cells := _triptych(p,"Your people",false)
	var a: Rect2 = cells[0]
	var b: Rect2 = cells[1]
	var c: Rect2 = cells[2]
	for i in ConvoyState.ORIGINS.size():
		var row := Rect2(a.position+Vector2(0,57+i*43),Vector2(a.size.x,41))
		_item(row,"origin%d"%i,ConvoyState.ORIGINS[i].title,i==draft.origin,"",24)
	ink(Rect2(a.position+Vector2(0,192),Vector2(a.size.x,42)),"ASPIRATION",CRT,21,lime)
	for i in ConvoyState.AIMS.size():
		var row := Rect2(a.position+Vector2(0,237+i*43),Vector2(a.size.x,41))
		_item(row,"aim%d"%i,ConvoyState.AIMS[i].title,i==draft.aim,"",24)
	_name(Rect2(c.position,Vector2(c.size.x,55)),"company","")
	var banner := Rect2(b.position+Vector2(7,10),Vector2(b.size.x-14,179))
	box(banner.grow(4),BLACK,3,RIM,1)
	Flag.paint(self,banner,draft)
	scan(banner)
	for i in 3:
		_selector(Rect2(b.position+Vector2(0,221+i*63),Vector2(b.size.x,55)),["mark","flag","pattern"][i],true)
	_head(c.grow_individual(0,-75,0,0),ConvoyState.ORIGINS[draft.origin].title)
	paragraph(c.grow_individual(0,-135,0,0),ConvoyState.ORIGINS[draft.origin].effect,BODY,24,BONE)
	_head(c.grow_individual(0,-229,0,0),ConvoyState.AIMS[draft.aim].title)
	paragraph(c.grow_individual(0,-290,0,0),ConvoyState.AIMS[draft.aim].effect,BODY,24,BONE)


func _deputies(p: Vector2) -> void:
	var cells := _triptych(p,"Appoint a right hand")
	var a: Rect2 = cells[0]
	var c: Rect2 = cells[2]
	var idx := 0
	for id in Crew:
		var r := Rect2(a.position+Vector2(0,57+idx*58),Vector2(a.size.x,54))
		_item(r,id,Crew[id].name,id==draft.deputy,Crew[id].role,24)
		idx += 1
	var who: Dictionary = Crew[draft.deputy]
	_head(c,who.name)
	paragraph(c.grow_individual(0,-62,0,0),Cast.PITCH[draft.deputy],BODY,24,BONE)
	ink(Rect2(c.position+Vector2(0,192),Vector2(c.size.x,35)),"RIGHT HAND BONUS",TYPE,18,lime)
	paragraph(c.grow_individual(0,-237,0,0),who.effect,BODY,23,BONE)
	draw_rect(Rect2(c.position+Vector2(0,319),Vector2(c.size.x,1)),Color(lime,.54))
	paragraph(c.grow_individual(0,-333,0,0),"You can follow any of the six leads, whoever stands beside you.",BODY,20,dim)


func _review(p: Vector2) -> void:
	var cells := _triptych(p,draft.name)
	var a: Rect2 = cells[0]
	var c: Rect2 = cells[2]
	var job: Dictionary = ConvoyState.JOBS[draft.job]
	_pair(a,71,"Class",job.title)
	_pair(a,114,"Weapon",job.gun)
	_pair(a,157,"Armor",job.armor)
	_pair(a,200,"Right hand",Crew[draft.deputy].name)
	draw_rect(Rect2(a.position+Vector2(0,257),Vector2(a.size.x,1)),Color(lime,.65))
	var bonus := ConvoyState.bonuses(draft)
	_pair(a,264,"Health",str(100+int(bonus.get("max_hp",0))))
	_pair(a,300,"Damage",str(int(weapons[draft.job].game_damage)+int(bonus.get("damage",0))))
	_pair(a,336,"Resistance",str(bonus.get("resist",0)))
	if bonus.get("metal",0)>0:
		_pair(a,372,"Junk","+%d metal per batch" % bonus.metal)
	_head(c,draft.company)
	var r := Rect2(c.position+Vector2(11,70),Vector2(c.size.x-22,188))
	Flag.paint(self,r,draft)
	scan(r)
	_pair(c,279,"Origin",ConvoyState.ORIGINS[draft.origin].title)
	_pair(c,322,"Aspiration",ConvoyState.AIMS[draft.aim].title)
	_pair(c,365,"Present","7 survivors")


# Original character record actions and models, reflowed for actual device
# coordinates. The compact content is a scrolling column, not a tiny copy.
func _compact_creator() -> void:
	layout()
	frame = Rect2()
	draw_rect(Rect2(Vector2.ZERO,size),Color("0b0907e6"))
	casework(Rect2(Vector2.ZERO,size),false)
	var margin := 10.
	var width := size.x-2.*margin
	var chip := (width-4.*8.)/5.
	for i in PAGES.size():
		var at := Rect2(margin+i*(chip+8.),10.,chip,46.)
		var id := "tab%d"%i
		target(id,at,false)
		ink(relief(at,i==page,i==page or cursor==id),["ID","Class","Convoy","Deputy","Review"][i].to_upper(),LABEL,18,IVORY if i==page else gold,1,true)
	ink(Rect2(margin,62.,width,26.),"TX-77 / "+PAGES[page].to_upper(),CRT,19,lime,1)
	var foot_y := size.y-58.
	var body := Rect2(margin,92.,width,maxf(90.,foot_y-98.))
	var portrait := size.x<size.y
	var picture: Rect2
	if portrait:
		var high := clampf(body.size.y*.24,122.,178.)
		picture = Rect2(body.position,Vector2(body.size.x,high))
		compact_area = Rect2(body.position+Vector2(0,high+8.),Vector2(body.size.x,body.size.y-high-8.))
	else:
		var wide := clampf(body.size.x*.32,200.,330.)
		picture = Rect2(body.position,Vector2(wide,body.size.y))
		compact_area = Rect2(body.position+Vector2(wide+8.,0),Vector2(body.size.x-wide-8.,body.size.y))
	if page==2:
		glass(picture)
		Flag.paint(self,picture.grow(-14.),draft)
		scan(picture.grow(-14.),.025)
	else:
		_compact_preview(picture)
	glass(compact_area)
	var height: float = [7.*54.+8.,5.*54.+136.,(1.+3.+4.+3.)*54.+88.,6.*54.+140.,340.][page]
	compact_max_scroll = maxf(0.,height-compact_area.size.y)
	compact_scroll = clampf(compact_scroll,0.,compact_max_scroll)
	match page:
		0:
			_compact_name(0.,"name","Character")
			for i in FIELDS.size():
				_compact_selector(54.+i*54.,FIELDS[i])
		1:
			for i in ConvoyState.JOBS.size():
				var job: Dictionary = ConvoyState.JOBS[i]
				_compact_item(i*54.,"job%d"%i,job.title,draft.job==i,job.gun)
			var job: Dictionary = ConvoyState.JOBS[draft.job]
			_compact_words(270.,132.,job.title+" / "+job.armor,job.effect)
		2:
			_compact_name(0.,"company","Convoy")
			_compact_words(54.,26.,"ORIGIN","")
			for i in ConvoyState.ORIGINS.size():
				var row: Dictionary=ConvoyState.ORIGINS[i]
				_compact_item(82.+i*54.,"origin%d"%i,row.title,draft.origin==i)
			_compact_words(244.,26.,"ASPIRATION","")
			for i in ConvoyState.AIMS.size():
				var row: Dictionary=ConvoyState.AIMS[i]
				_compact_item(272.+i*54.,"aim%d"%i,row.title,draft.aim==i)
			for i in 3:
				_compact_selector(488.+i*54.,["mark","flag","pattern"][i])
		3:
			var i:=0
			for id in Crew:
				var who: Dictionary=Crew[id]
				_compact_item(i*54.,id,who.name,draft.deputy==id,who.role)
				i+=1
			_compact_words(324.,136.,Crew[draft.deputy].name,Crew[draft.deputy].effect)
		4:
			var job: Dictionary=ConvoyState.JOBS[draft.job]
			_compact_words(0.,118.,draft.name+" / "+job.title,job.gun+" | "+job.armor+"\nDeputy: "+Crew[draft.deputy].name)
			_compact_words(120.,118.,draft.company,ConvoyState.ORIGINS[draft.origin].title+" / "+ConvoyState.AIMS[draft.aim].title+"\n7 survivors")
			var metal := int(ConvoyState.bonuses(draft).get("metal",0))
			_compact_words(240.,90.,"SIGN MANIFEST","+%d metal per batch of junk scrapped" % metal if metal else "Your choices govern supplies, abilities and the convoy's first watch.")
	var back_w := minf(118.,width*.27)
	var next_w := minf(152.,width*.30)
	button("back",Rect2(margin,foot_y,back_w,48.),"Back")
	button("next",Rect2(size.x-margin-next_w,foot_y,next_w,48.),"Sign" if page==4 else "Next",true)
	if compact_max_scroll>0.:
		var mid := margin+back_w+8.
		button("scroll_up",Rect2(mid,foot_y,44.,48.),"Up")
		button("scroll_down",Rect2(mid+52.,foot_y,44.,48.),"Down")
		var thumb := compact_area.size.y*compact_area.size.y/maxf(compact_area.size.y,height)
		draw_rect(Rect2(compact_area.end.x-5.,compact_area.position.y+(compact_area.size.y-thumb)*compact_scroll/maxf(1.,compact_max_scroll),3.,thumb),lime)


func _compact_preview(r: Rect2) -> void:
	glass(r)
	var viewer := r.grow_individual(-8.,-8.,-8.,-56.)
	frame = viewer
	var res := Vector2i((viewer.size*1.32).round())
	if face.size!=res:
		face.size = res
	draw_texture_rect(face.get_texture(),viewer,false)
	scan(viewer,.033)
	var y := r.end.y-50.
	var mid := r.size.x-116.
	button("turn_left",Rect2(r.position.x+6.,y,44.,44.),"<")
	button("zoom",Rect2(r.position.x+58.,y,mid,44.),"Body" if near_view else "Face")
	button("turn_right",Rect2(r.end.x-50.,y,44.,44.),">")


func _compact_row(y:float,h:=50.) -> Rect2:
	return Rect2(compact_area.position+Vector2(6.,y-compact_scroll+4.),Vector2(compact_area.size.x-14.,h))


func _compact_visible(r:Rect2) -> bool:
	return compact_area.encloses(r.grow(3.))


func _compact_item(y:float,id:String,title:String,selected:bool,aside:="") -> void:
	var r := _compact_row(y)
	if _compact_visible(r):
		_item(r,id,title,selected,aside,20)


func _compact_name(y:float,id:String,label:String) -> void:
	var r := _compact_row(y)
	if not _compact_visible(r):
		return
	button(id,r,label+": "+draft[id])


func _compact_selector(y:float,id:String) -> void:
	var r := _compact_row(y)
	if not _compact_visible(r):
		return
	var value := int(draft[id])
	var label: String = INFO[id][0] if id!="flag" else "Palette"
	var word: String = INFO[id][1][value] if id!="flag" else Flag.SCHEMES[value][0]
	var span := clampf(r.size.x*.30,75.,130.)
	var left := Rect2(r.position+Vector2(span,3.),Vector2(44.,44.))
	var right := Rect2(r.end-Vector2(44.,47.),Vector2(44.,44.))
	target(id,Rect2(r.position,Vector2(span-3.,50.)))
	ink(Rect2(r.position,Vector2(span-5.,50.)),label,BODY,18,BONE)
	button("-"+id,left,"<")
	button("+"+id,right,">")
	ink(Rect2(left.end.x+6.,r.position.y,maxf(4.,right.position.x-left.end.x-12.),50.),word,CRT,18,lime,1)


func _compact_words(y:float,h:float,title:String,copy:String) -> void:
	var r := _compact_row(y,h)
	if not _compact_visible(r):
		return
	ink(Rect2(r.position,Vector2(r.size.x,28.)),title,CRT,19,lime)
	if copy:
		paragraph(Rect2(r.position+Vector2(0,32.),Vector2(r.size.x,maxf(1.,h-34.))),copy,BODY,20,BONE)
