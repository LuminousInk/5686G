extends RefCounted

# Every name belongs to a single lot. Face its surviving public street even
# where the original model's local front points into the back alley.
const Kit = preload("res://world/civic.gd")
const STORES := {
	Vector2i(-125,3367):["CONGRESS  RADIO",2,"305453",0],
	Vector2i(-117,3298):["DRY  GOODS",-1,"91432d",1],
	Vector2i(244,3347):["EAST SIDE",2,"675238",2],
	Vector2i(-7,-2060):["BRAZOS  CO-OP",2,"8f5826",0],
	Vector2i(79,-2104):["FEED  &  SEED",0,"734836",1],
	Vector2i(-362,-2010):["FREIGHT",1,"485544",2],
	Vector2i(-1423,-6213):["HOTEL",1,"803824",2],
	Vector2i(-2606,-5799):["PACKING  CO.",1,"315454",0],
	Vector2i(-925,7215):["POSADA  LUNA",-1,"315058",0],
	Vector2i(-958,7241):["MERCADO",1,"ae502c",1],
	Vector2i(-911,7181):["BOTICA",-1,"566448",2]
}
const IRON := "3c3130"
const CREAM := "f6d18a"
const WIRE := "564334"
const COPPER := "915437"
var kit = Kit.new()


func fit(survey,job: Dictionary,corner: Vector2i,at: Vector3,span: Vector3,rotation: Basis) -> void:
	var entry: Array = STORES[corner]
	var side: int = entry[1]
	var across := span.x if side%2==0 else span.z
	var depth := span.z if side%2==0 else span.x
	var root := Node3D.new()
	root.name = "Frontage_%d_%d"%[corner.x,corner.y]
	root.basis = rotation*Basis(Vector3.UP,side*PI*.5)
	root.position = at+root.basis.z*(depth*.5+.038)
	job.body.add_child(root)
	var wide := minf(8.63,across*.82)
	preload("res://world/cities/stoop.gd").new().build(survey,job,root,corner,across)
	var y := minf(span.y-.21,3.64)
	var mode: int = entry[3]
	var ink: String = entry[2]
	var p := Vector3(0,y,.137)
	if mode==2:
		wide = minf(5.7,wide)
		y = minf(6.36,span.y-.76)
		p = Vector3(.14*across,y,.215)
		mast(Vector3(-.35*across,y-.16,.06),minf(9.3,span.y-y+1.6))
	elif mode==0:
		mast(Vector3(-.345*across,y-.3,.05),minf(11.1,span.y-y+2.32))
	panel(root,p,wide,entry[0],ink,mode)
	# The feed store has an open roof and a recessed loading dock. Its
	# projecting roadside sign needs its own feet on the concrete apron.
	if corner==Vector2i(79,-2104):
		for flank: float in [-1.,1.]:
			var post := Vector3(flank*wide*.425,y*.5-.04,.027)
			kit.place("steel",post,Vector3(.124,y+.19,.138),IRON)
			kit.place("steel",Vector3(post.x,.117,post.z),Vector3(.285,.34,.26),COPPER)
			kit.place("steel",Vector3(post.x,y-.98,-.391),Vector3(.108,.105,1.36),WIRE,
				Basis(Vector3.RIGHT,.81))
			var pin := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(.13,y,.14)
			pin.shape = box
			pin.transform = root.transform*Transform3D(Basis.IDENTITY,post)
			job.body.add_child(pin)
	if mode!=2:
		awning(Vector3(0,y-.64,.074),wide,ink,corner.x)
	else:
		drain(Vector3(.386*across,0,.09),minf(12.4,span.y-.2))
	if mode==0:
		drain(Vector3(.443*across,0,.091),span.y+.13)
	kit.publish(root,"wayfinding",span)


func panel(root: Node3D,p: Vector3,width: float,title: String,ink: String,mode: int) -> void:
	var high := 1.45 if mode==2 else 1.075
	for flank: float in [-1.,1.]:
		# Tie through the plaster into the lintel behind it.
		var brace := p+Vector3(width*.39*flank,0,-.58)
		kit.place("steel",brace,Vector3(.137,high+.33,1.14),IRON)
		kit.place("steel",p+Vector3(0,high*.478*flank,.088),Vector3(width+.04,.058,.061),CREAM)
		for n in 5:
			var point := Vector3(width*(n-2.)*.237,high*.373*flank,.102)
			kit.place("round",p+point,Vector3(.046,.046,.021),WIRE)
	kit.place("steel",p,Vector3(width,high,.155),ink)
	var font := preload("res://addons/phantom_camera/fonts/Nunito-Black.ttf")
	var bounds := font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,88)
	var scale_by := minf((width-.48)/bounds.x,high*.82/bounds.y)
	var letters := Label3D.new()
	letters.name = "Lettering"
	letters.font = font
	letters.font_size = 88
	letters.outline_size = 5
	letters.outline_modulate = Color("38291c")
	letters.pixel_size = scale_by
	letters.text = title
	letters.position = p+Vector3.BACK*.135
	letters.modulate = Color(CREAM)
	letters.visibility_range_end = 137.
	letters.visibility_range_end_margin = 8.
	root.add_child(letters)


func mast(p: Vector3,h: float) -> void:
	if h<1.:
		return
	kit.place("drum",p+Vector3.UP*h*.5,Vector3(.098,h,.098),IRON)
	for i in 3:
		var attach := p+Vector3(0,h*i*.34,-.279)
		kit.place("steel",attach,Vector3(.126,.105,.82),COPPER)
	var top := p+Vector3.UP*h
	var yaw := Basis(Vector3.UP,.73)
	kit.place("steel",top,Vector3(.07,.069,2.765),WIRE,yaw)
	for i in 7:
		var v := yaw*Vector3(0,0,(i-3.)*.43)
		var bend := yaw*Basis(Vector3.BACK,-.04-.093*float(i==5))
		kit.place("steel",top+v,Vector3(1.87-.19*i,.044,.041),COPPER,bend)


func awning(p: Vector3,w: float,tone: String,seed_value: int) -> void:
	var posts := Basis(Vector3.RIGHT,.19)
	var n := maxi(4,int(w/.87))
	var pitch := w/n
	var break_at := posmod(seed_value,n-1)
	for i in n:
		var x := (i+.5)*pitch-w*.5
		var axis := posts
		if i==break_at:
			axis = Basis(Vector3.RIGHT,.54)
		var hinge := p+Vector3(x,0,0)
		var spot := hinge+axis*Vector3(0,0,.813)
		var panel_tone := tone if i%2==0 else "b28e60"
		kit.place("steel",spot,Vector3(pitch+.028,.066,1.73),panel_tone,axis)
		for j in 5:
			var seam := spot+axis*Vector3((j-2.5)*pitch*.2,.044,0)
			kit.place("steel",seam,Vector3(.037,.053,1.69),panel_tone,axis)
		if i!=break_at:
			kit.place("steel",spot+axis*Vector3(0,-.098,.836),Vector3(pitch,.222,.044),tone,axis)
		if i==0 or i==n-1:
			var strut := Basis(Vector3.RIGHT,-.59)
			kit.place("steel",hinge+Vector3(0,-.54,.457),Vector3(.07,.077,1.3),WIRE,strut)


func drain(p: Vector3,h: float) -> void:
	var base := p+Vector3.UP*.23
	kit.place("drum",base+Vector3.UP*h*.5,Vector3(.188,h,.188),COPPER)
	for i in range(0,int(h),3):
		kit.place("steel",base+Vector3(0,i,-.081),Vector3(.28,.1,.437),IRON)
	kit.place("drum",p+Vector3(0,.134,.119),Vector3(.195,.35,.195),COPPER,Basis(Vector3.RIGHT,-.81))
