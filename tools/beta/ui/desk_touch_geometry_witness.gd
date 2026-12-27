extends SceneTree

const GEO = preload("res://beta/desk_touch_geometry.gd")
const SIZES := [Vector2(480,270),Vector2(568,320),Vector2(640,360),
	Vector2(844,390),Vector2(854,480)]
var checked := 0
var failed := 0

func _initialize():
	call_deferred("run")

func expect(ok:bool,label:String):
	checked+=1
	if not ok:
		failed+=1
		push_error(label)

func run():
	for size in SIZES:
		var g := GEO.layout(size)
		var rows: Array[Rect2] = g.rows
		var screen := Rect2(Vector2.ZERO,size)
		var row_h := floorf((size.y-56.0)/6.0)
		expect(GEO.compact(size),"compact scope "+str(size))
		expect(rows.size()==6,"six exact destinations")
		expect(g.row_height==row_h,"max uniform row height for fixed footer and margins")
		expect(g.row_height>=44.0 if size.y>=320.0 else g.row_height<44.0,"44 pixels where physically fit")
		expect(screen.encloses(g.right) and g.right.size.x>0,"actual image pane inside")
		for i in 6:
			var row:Rect2=rows[i]
			expect(screen.encloses(row) and row.size.y==row_h and row.size.x>=44.0,"row dimensions")
			expect(GEO.hit(size,row.get_center(),true)==i,"running center "+str(i))
			expect(GEO.hit(size,row.get_center(),false)==i,"initial center "+str(i))
			expect(GEO.hit(size,Vector2(row.position.x,row.get_center().y),true)==i,"left included")
			expect(GEO.hit(size,Vector2(row.end.x,row.get_center().y),true)==-10,"right excluded")
			expect(GEO.hit(size,Vector2(row.get_center().x,row.end.y),true)==(i+1 if i<5 else -10),"adjacent bottom no overlap")
		var resume:Rect2=g.resume
		var quit_running:Rect2=g.quit_running
		var quit_initial:Rect2=g.quit_initial
		expect(screen.encloses(resume) and screen.encloses(quit_running) and screen.encloses(quit_initial),"footer inside")
		expect(resume.size.y==44.0 and quit_running.size.y==44.0 and quit_initial.size.y==44.0,"44px footer")
		expect(rows[5].end.y<=resume.position.y and not resume.intersects(quit_running),"footer disjoint")
		expect(GEO.hit(size,resume.get_center(),true)==-1,"resume running")
		expect(GEO.hit(size,quit_running.get_center(),true)==-2,"quit running")
		expect(GEO.hit(size,quit_initial.get_center(),false)==-2,"quit initial")
		expect(GEO.hit(size,resume.get_center(),false)==-2,"no initial resume")
		expect(GEO.hit(size,g.right.get_center(),true)==-10,"image not a destination")
		expect(GEO.hit(size,Vector2(resume.end.x+1,resume.get_center().y),true)==-10,"footer gap")
		print(JSON.stringify({"size":[size.x,size.y],"row_height":row_h,
			"row_width":rows[0].size.x,"footer_height":resume.size.y}))
	for size in [Vector2(1280,720),Vector2(1920,1080),Vector2(960,540),Vector2(390,844),Vector2(480,260)]:
		expect(not GEO.compact(size),"leave desktop/portrait/out-of-scope path unchanged "+str(size))
	print("DESK_GEOMETRY_WITNESS %s %d/%d" % ["PASS" if failed==0 else "HOLD",checked-failed,checked])
	quit(0 if failed==0 and checked==255 else 1)
