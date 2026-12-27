extends RefCounted

# A surveyed entrance is tied to the sign fascia, including shops facing the
# short side of the parcel. All offsets below are in the frontage frame.
const Kit = preload("res://world/civic.gd")
const REBAR := "5c473a"
const PIPE := "7f4834"
var iron = Kit.new()
var job: Dictionary
var frontage := Transform3D.IDENTITY


func stair(p: Vector3,size: Vector3,tone: Color) -> void:
	var pose := frontage*Transform3D(Basis.IDENTITY,p)
	var box := BoxShape3D.new()
	box.size = size
	var body: StaticBody3D = job.body
	var owner := body.create_shape_owner(body)
	body.shape_owner_set_transform(owner,pose)
	body.shape_owner_add_shape(owner,box)
	job.batch.add(pose.scaled_local(size),tone)


func handrail(start: Vector3,end: Vector3,paint: String) -> void:
	var direction := end-start
	var tilt := Basis(Quaternion(Vector3.UP,direction.normalized()))
	var top := (start+end)*.5+Vector3.UP*.91
	iron.place("drum",top,Vector3(.068,direction.length()+.15,.068),paint,tilt)
	iron.place("drum",top-Vector3.UP*.46,Vector3(.042,direction.length(),.042),REBAR,tilt)
	var poles := maxi(1,ceili(direction.length()/1.9))
	for i in poles+1:
		var foot := start.lerp(end,float(i)/poles)
		iron.place("drum",foot+Vector3.UP*.425,Vector3(.062,1.04,.062),REBAR)
		iron.place("drum",foot+Vector3.UP*.07,Vector3(.108,.215,.108),paint)


func build(survey,work: Dictionary,root: Node3D,corner: Vector2i,width: float) -> void:
	job = work
	frontage = root.transform
	var p := frontage.origin
	var grade := float(survey.grade(job,p))
	if p.y-grade<.065:
		return
	var wide := minf(4.9,width*.80)
	var stone := Color(.30,.245,.201,.61)
	var edge := Color(.396,.339,.29,.54)
	# The steep feed-store frontage falls away faster than the stairs.
	# Turn along the uphill side of the loading dock there.
	var across := corner==Vector2i(79,-2104)
	var run := Vector3.BACK
	var mid := Vector3(0,0,.54)
	var tread := minf(3.04,wide-.31)
	var sign_x := 1.
	if across:
		var flank := frontage.basis.x*3.
		sign_x = -1. if survey.grade(job,p-flank)>survey.grade(job,p+flank) else 1.
		run = Vector3.RIGHT*sign_x
		mid.z = 1.185
		tread = 1.91
	var apron := 2.*mid.z+.24
	var start := mid+run*((wide if across else apron)*.5-.066)
	var step_count := 1
	var rise := 0.
	for n in range(1,23):
		var bottom := frontage*(start+run*(n*.322))
		rise = p.y-float(survey.grade(job,bottom))
		step_count = n
		if rise<.202*(n+1):
			break
	var height := clampf(rise/(step_count+1),.075,.211)
	var plinth := maxf(.27,p.y-grade+.32)
	stair(mid-Vector3.UP*plinth*.5,Vector3(wide,plinth,apron),stone)
	var dims := Vector3(.34,.264,tread) if across else Vector3(tread,.264,.34)
	for n in step_count:
		var point := start+run*((n+.5)*.322)-Vector3.UP*((n+1)*height+.132)
		stair(point,dims,edge if n%3==1 else stone)
	if step_count>=3:
		var along := Vector3.BACK if across else Vector3.RIGHT
		var delta := run*(step_count*.322)-Vector3.UP*(step_count*height)
		for s: float in [-1.,1.]:
			var rail := start+along*(s*(tread*.5-.074))
			handrail(rail,rail+delta,PIPE)
			if not across:
				handrail(rail,rail-Vector3.BACK*.92,REBAR)
		if across:
			handrail(Vector3(wide*-.46,0,apron-.165),Vector3(wide*.46,0,apron-.165),REBAR)
		iron.publish(root,"entry",Vector3(wide,rise,apron))
	job = {}
