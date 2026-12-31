extends SceneTree
const Profile := preload("res://afterstorm/gameplay_service_profile.gd")
var passes := 0
var failures := 0


func expect(value: bool, label: String) -> void:
	if value:
		passes+=1
		print("AFTERSTORM_PROFILE PASS ",label)
	else:
		failures+=1
		print("AFTERSTORM_PROFILE FAIL ",label)


func _initialize() -> void:
	expect(Profile.choose("","",true,true,false)==Profile.GAMEPLAY,"ordinary desktop First Watch export selects gameplay")
	expect(Profile.choose("","",true,true,true)==Profile.GAMEPLAY,"ordinary desktop First Watch editor selects gameplay")
	expect(Profile.choose("","",false,true,true).is_empty(),"legacy desktop never selects gameplay")
	expect(Profile.choose("","",true,false,false).is_empty(),"mobile and web default remain disabled")
	expect(Profile.choose("1","",true,true,true)==Profile.STRICT,"explicit strict owner request never falls back")
	expect(Profile.choose("1","1",true,true,true)==Profile.GAMEPLAY,"explicit editor gameplay review preserved")
	expect(Profile.choose("1","1",true,false,false).is_empty(),"explicit partial export outside editor is not silently enabled")
	expect(Profile.choose("0","",true,true,true).is_empty(),"explicit no-service override remains available")
	print("AFTERSTORM_PROFILE_RESULT ",passes,"/",failures," fixture_only=true")
	quit(0 if failures==0 else 2)
