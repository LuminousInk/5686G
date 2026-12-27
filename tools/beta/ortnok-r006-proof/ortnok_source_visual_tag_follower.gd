extends RefCounted
# Exact authorized fictional visual-only original source attachment.
# Original source author hides held visuals on dead entities.
# No gameplay events, physics, weapon behavior or functional effects.
const GLB_SHA="0cb89221c181861a4347644ca63eb3976e03a29d9265f9dfe2821cf4ac36c361"
const TAG_SHA="ab5738880d2bfacc902e7e3e9534e6a53afaddd7c9738b8287795ef79074d541"
const VISIBLE=["stand1","walk1","shoot_rifle"]
const HIDDEN=["death2","dead2"]
static func vec(a:Array)->Vector3:
	return Vector3(float(a[0]),float(a[1]),float(a[2]))
static func load_data(path:String)->Dictionary:
	if FileAccess.get_sha256(path)!=TAG_SHA:
		return {}
	var d=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary or d.get("glb_sha256")!=GLB_SHA or d.get("rows",{}).size()!=23 or d.get("clips",{}).size()!=3:
		return {}
	if d.get("hidden_clips")!=HIDDEN:
		return {}
	return d
static func sync(visual:MeshInstance3D,ap:AnimationPlayer,d:Dictionary,allow_paused_preview:=false)->bool:
	if not is_instance_valid(visual) or not is_instance_valid(ap):
		return false
	var name=String(ap.current_animation)
	# Native Godot pause clears current_animation but retains exact assigned_animation.
	# Only explicitly requested source preview/proof may read that paused assignment.
	if name.is_empty() and allow_paused_preview and not ap.is_playing():
		name=String(ap.assigned_animation)
	if name in HIDDEN:
		visual.hide()
		return true
	if not name in VISIBLE or not d.has("clips") or not d.clips.has(name):
		visual.hide()
		return false
	var c=d.clips[name]
	var first=int(c.first)
	var last=int(c.last)
	var fps=float(c.fps)
	var count=last-first+1
	var source_time=ap.current_animation_position
	if not is_finite(source_time) or source_time<0:
		visual.hide();return false
	var q=source_time*fps
	# Avoid native float timestamp rounding selecting the preceding authored key.
	var nearest=roundf(q)
	if absf(q-nearest)<.00001:q=nearest
	if c.loop:
		q=fposmod(q,float(count))
	else:
		q=clampf(q,0,float(count-1))
	var k=floori(q)
	var f=first+k
	var nxt=first+((k+1)%count) if c.loop else mini(f+1,last)
	var frac=q-float(k)
	var ra=d.rows.get(str(f),{})
	var rb=d.rows.get(str(nxt),{})
	if ra.is_empty() or rb.is_empty():
		visual.hide();return false
	var cols:Array[Vector3]=[]
	for i in 3:
		var a=vec(ra.basis_columns[i])
		var b=vec(rb.basis_columns[i])
		# Source renderer: exact integer tag axes; otherwise each axis lerps then normalizes.
		var axis=a if frac==0.0 else a.lerp(b,frac).normalized()
		if not axis.is_finite() or axis.length()<.99:
			visual.hide();return false
		cols.append(axis)
	var origin=vec(ra.origin).lerp(vec(rb.origin),frac)
	var basis=Basis(cols[0],cols[1],cols[2])
	if not origin.is_finite() or not basis.is_finite() or basis.determinant()<.95:
		visual.hide();return false
	visual.transform=Transform3D(basis,origin)
	visual.show()
	return true
