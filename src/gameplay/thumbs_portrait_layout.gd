extends RefCounted
# Pure presentation-only reflow. Action IDs, labels, order and dispatch survive.
const TOP={
 "walk":{"Escape":0,"Tab":1,"B":2,"H":3},
 "drive":{"E":0,"C":1,"Escape":2},
 "build":{"B":0,"Z":1,"T":2,"PageDown":3,"PageUp":4},
 "map":{"Escape":0,"B":1},
 "pad":{"Tab":0}
}
const GRID={
 "walk":{"aim":0,"R":1,"swap":2,"Space":3,"E":4,"T":5},
 "drive":{"brake":0,"hand":1,"boost":2,"bomb":3,"fire":4},
 "build":{"Q":0,"E":1,"5":2,"Y":3,"C":0,"X":1,"F":3,"Escape":0}
}
const PRIMARY={"walk":["fire"],"drive":["gas"],"build":["act","G"]}
static func portrait(size:Vector2)->bool:
 return size.x>0 and size.y>0 and size.x<size.y
static func unit(size:Vector2)->float:
 return minf(size.x/320.,size.y/568.)
static func ink_unit(size:Vector2)->float:
 return unit(size) if portrait(size) else size.y/720.
static func stick_center(size:Vector2)->Vector2:
 var u:=unit(size) if portrait(size) else size.y/720.
 return Vector2(65.*u,size.y-92.*u) if portrait(size) else Vector2(165.*u,size.y-265.*u)
static func stick_radius(size:Vector2)->float:
 return 46.*unit(size) if portrait(size) else 78.*size.y/720.
static func stick_draw_unit(size:Vector2)->float:
 return unit(size)*(46./78.) if portrait(size) else size.y/720.
static func cell(id:String,size:Vector2,mode:String)->Dictionary:
 var u:=unit(size)
 var top:Dictionary=TOP.get(mode,{})
 if top.has(id):
  return {"at":Vector2(size.x-(28.+54.*float(top[id]))*u,28.*u),"r":20.*u}
 if id=="V" and mode in ["walk","map"]:
  return {"at":Vector2(size.x*.5,88.*u),"r":22.*u}
 if mode=="pad":
  var menu={"Up":Vector2(size.x-28.*u,size.y-210.*u),"Down":Vector2(size.x-28.*u,size.y-145.*u),"Enter":Vector2(size.x-28.*u,size.y-80.*u),"Q":Vector2(28.*u,size.y-210.*u),"E":Vector2(28.*u,size.y-145.*u)}
  if menu.has(id):return {"at":menu[id],"r":22.*u}
 if id in PRIMARY.get(mode,[]):
  return {"at":Vector2(size.x-43.*u,size.y-92.*u),"r":30.*u}
 var grid:Dictionary=GRID.get(mode,{})
 if grid.has(id):
  var i:int=grid[id]
  return {"at":Vector2(size.x-(36.+62.*(i%2))*u,size.y-(174.+63.*floori(i/2.))*u),"r":22.*u}
 # Other current contexts expose just Escape as an overlay; front has no pads.
 if id=="Escape" and mode not in ["walk","drive","build","map","pad"]:
  return {"at":Vector2(size.x-28.*u,28.*u),"r":22.*u}
 return {}
static func apply(pads:Array,size:Vector2,mode:String)->void:
 if not portrait(size):return
 var planned:Array=[]
 for p in pads:
  var c:=cell(p.id,size,mode)
  if c.is_empty():return # unknown future mode/action; preserve existing list
  for q in planned:
   if c.at.distance_to(q.at)<1.18*(c.r+q.r):return # no ambiguous hits
  planned.append(c)
 for i in pads.size():
  pads[i].at=planned[i].at;pads[i].r=planned[i].r


static func page_touch(game,event: InputEventScreenTouch) -> void:
 if event.pressed and not event.canceled:
  game.news.take(event)


static func wrist_tabs(thumbs) -> void:
 # Keep large tab targets beside the wearable; the flat page keeps its own tabs.
 if thumbs.game.wrist.up() and thumbs.size.y>0:
  var left: float = thumbs.size.x/(thumbs.size.y/720.)-70.
  thumbs.pad("Q","TAB -",left,430,48)
  thumbs.pad("E","TAB +",left,300,48)
