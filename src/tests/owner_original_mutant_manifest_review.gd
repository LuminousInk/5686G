extends SceneTree
const Contract=preload("res://private_preview/owner_original_mutant_contract.gd")
const Adapter=preload("res://private_preview/owner_original_mutant_base.gd")
var failed:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	print("GENERIC_MUTANT_CONTRACT ","PASS " if ok else "HOLD ",label)
	failed+=int(not ok)
func run()->void:
	var rows:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("GENERIC_TEST_INDEX")))
	var model:=OS.get_environment("MUTANT_LAB_SOURCE")
	var pin:=OS.get_environment("MUTANT_LAB_SHA256")
	var good:Dictionary=rows.valid
	OS.unset_environment(Adapter.FLAG)
	check(Adapter.prepare() and Adapter.instance_model()==null and Adapter.template==null,"default off never mounts model")
	check(not Contract.verify(good.path,good.sha,model,pin).is_empty(),"actual privately supplied six clip/seven proof contract")
	check(Contract.verify(good.path,"0".repeat(64),model,pin).is_empty(),"wrong separately supplied manifest digest rejected")
	for label in rows:
		if label=="valid":continue
		var row:Dictionary=rows[label]
		check(Contract.verify(row.path,row.sha,model,pin).is_empty(),"invalid owner manifest rejected: "+str(label))
	OS.set_environment(Adapter.FLAG,"1")
	OS.set_environment(Adapter.MANIFEST,good.path)
	OS.set_environment(Adapter.MANIFEST_SHA,good.sha)
	if not Adapter.prepare():check(false,"actual native model/clip lifecycle");quit(2);return
	var a:=Adapter.instance_model()
	var b:=Adapter.instance_model()
	check(a!=null and b!=null and a!=b,"two real independent native display instances")
	if a and b:
		root.add_child(a);root.add_child(b)
		var a_rig:Skeleton3D=a.find_children("*","Skeleton3D",true,false)[0]
		var b_rig:Skeleton3D=b.find_children("*","Skeleton3D",true,false)[0]
		var player:AnimationPlayer=a.find_children("*","AnimationPlayer",true,false)[0]
		check(a_rig!=b_rig and a_rig.get_bone_count()==201 and player.has_animation("Motion") and player.get_animation_list().size()==7,"actual original rig/Motion + six independent review clips")
		for clip:String in Adapter.ACTIONS:
			var id:="owner_original_mutant/"+clip
			player.play(id);player.advance(.05)
			check(player.current_animation==id,"actual native animation resource selected "+clip)
		a.queue_free();b.queue_free();await process_frame
	elif a:a.free()
	elif b:b.free()
	Adapter.cleanup()
	OS.unset_environment(Adapter.FLAG)
	check(Adapter.prepare() and Adapter.instance_model()==null and Adapter.template==null,"explicit cleanup/default-off lifecycle")
	print("GENERIC_MUTANT_CONTRACT_RESULT failures=",failed," scope=isolated resource lifecycle only, no current actor or campaign proof")
	quit(0 if failed==0 else 2)
