extends RefCounted

const Standard = preload("res://world/cities/standards.gd")
const CREST := preload("res://world/cities/ashen_order.svg")


static func hang(parent: Node3D,top: Vector3,yaw: float,width: float,height: float,variant: int) -> void:
	Standard.hang(parent,top,yaw,width,height,variant,CREST,"OrderOfTheAshenRose")


static func post(root: Node3D,slot: String) -> void:
	var block := (int(slot.get_slice("_",2))-1)/4
	match block:
		0:
			hang(root,Vector3(-6.68,10.62,-6.38),PI,2.96,6.71,2)
			hang(root,Vector3(6.68,10.62,-6.38),PI,2.96,7.66,1)
		1: hang(root,Vector3(8.18,10.78,2.7),-1.22,3.09,8.7,3)
		3: hang(root,Vector3(-8.12,13.18,-1.86),1.08,3.66,9.32,4)
		4:
			hang(root,Vector3(-5.43,10.61,1.82),.09,2.39,6.72,2)
			hang(root,Vector3(5.43,10.61,1.82),-.126,2.39,6.23,0)
		5:
			hang(root,Vector3(-6.36,11.47,6.42),.14,3.12,7.89,1)
			hang(root,Vector3(6.36,11.47,6.42),-.14,3.12,7.1,4)
