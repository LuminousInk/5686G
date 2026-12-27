from math import sin,cos,pi
def vignette(d,x,y,k):
    ink,cream,red,teal,gold='#1b3737','#fff0be','#b33f28','#458183','#eda638'
    def line(ps,c=ink,w=3):
        d.line([(x+i,y+j) for i,j in ps],c,w,joint='curve')
    def poly(ps,c):
        d.polygon([(x+i,y+j) for i,j in ps],c,ink,3)
    def box(a,b,c,e,col=cream):
        d.rectangle((x+a,y+b,x+c,y+e),col,ink,3)
    def oval(a,b,r,s,col=cream):
        d.ellipse((x+a-r,y+b-s,x+a+r,y+b+s),col,ink,3)
    def star(a,b,r):
        poly([(a+sin(t*pi/5)*r*(.48 if t%2 else 1),b-cos(t*pi/5)*r*(.48 if t%2 else 1)) for t in range(10)],gold)
    oval(0,-37,61,52,gold if k not in ['dealey','carswell','paluxy'] else '#89964b')
    for i in range(-2,3):
        line([(-91+i*4,-32+i*9),(83+i*4,-32+i*9)],cream,3)
    oval(0,2,98,7,ink)
    if k=='dealey':
        for a,h in [(-66,33),(-41,55),(14,49),(52,40)]:
            box(a,-h,a+22,0,teal)
            for t in range(7,h-3,10):line([(a+5,-t),(a+13,-t)],cream)
        poly([(-16,0),(-7,-73),(6,-73),(15,0)],cream)
        oval(0,-75,27,24,teal)
        for j in [4,14]:oval(0,-75,j,23,None)
        line([(-26,-75),(26,-75)],cream)
        for i in [-17,0,17]:oval(i,-75,4,4,cream)
    elif k in ['capitol','robco','mission']:
        oval(0,-36,66 if k=='robco' else 31,40,teal if k=='robco' else red)
        line([(0,-95),(0,-74)],ink,5)
        box(-78,-34,78,0)
        if k=='mission':
            box(36,-68,65,0)
            oval(50,-68,14,15,red)
            box(45,-60,55,-43,ink)
            line([(50,-95),(50,-81)],ink,4)
            line([(44,-90),(56,-90)],ink,4)
        poly([(-39,-33),(0,-56),(39,-33)],cream)
        for a in [-64,-47,-29,-15,9,23,52]:box(a,-29,a+7,-4,teal)
        star(0,-44,9)
    elif k=='eden':
        # A vault hatch between the spillways.
        for a in [-79,38]:
            box(a,-49,a+41,0,teal)
            for i in [7,21]:box(a+i,-40,a+i+11,0)
        for i in range(10):
            t=i*pi/5
            box(41*cos(t)-8,-37+41*sin(t)-8,41*cos(t)+8,-37+41*sin(t)+8,ink)
        for r,c in [(43,cream),(35,teal),(27,ink)]:oval(0,-37,r,r,c)
        line([(-17,-49),(-4,-49),(-4,-37),(-17,-37),(-17,-25),(-4,-25)],gold,5)
        line([(17,-49),(4,-49),(4,-37),(17,-37),(17,-25),(4,-25)],gold,5)
    elif k=='river_walk':
        for a,h in [(-79,39),(-54,55),(28,48),(53,37)]:
            box(a,-h,a+25,-13,cream)
            box(a,-h-6,a+25,-h,red)
            for b in [4,15]:box(a+b,-h+6,a+b+6,-h+18,teal)
        oval(0,-6,59,34,teal)
        oval(0,3,44,30,cream)
        poly([(-54,-13),(58,-13),(40,4),(-35,4)],red)
        line([(-72,4),(-18,4),(0,8),(29,4),(64,4)],teal,6)
    elif k in ['waco_bridge','belton']:
        for i in [-68,52]:box(i,-57,i+16,0,red)
        if k=='waco_bridge':
            for i in range(-48,52,12):line([(i,-26-i*i/120),(i,-18)])
            line([(-60,-63),(-35,-37),(0,-26),(35,-37),(60,-63)])
        else:
            for i in [-40,0,40]:
                oval(i,-9,22,29,cream)
                oval(i,-6,14,22,teal)
        box(-86,-22,86,-14,cream)
        for j in range(3):line([(i,-7+j*7+3*sin(i*.21)) for i in range(-80+j*9,80-j*9,2)],teal,5)
    elif k=='wattz':
        for i in range(-3,4):
            for a in [-1,1]:box(i*15-3,-43+a*28,i*15+3,-31+a*28,cream)
        box(-62,-68,62,-6,teal)
        for a in [-1,1]:
            for j in range(4):line([(a*75,-61+j*16),(a*49,-61+j*16)],ink,5)
        box(-42,-60,42,-14,ink)
        poly([(-24,-51),(-10,-51),(-6,-34),(0,-46),(6,-34),(10,-51),(24,-51),(13,-21),(5,-21),(0,-30),(-6,-21),(-14,-21)],gold)
    elif k in ['poseidon','comanche_peak']:
        for a in [-68,-39,31]:
            if k=='comanche_peak':
                poly([(a-10,0),(a-2,-43),(a-6,-74),(a+22,-74),(a+18,-43),(a+27,0)],cream)
                oval(a+8,-74,15,5,teal)
            else:
                box(a,-84,a+13,-4,red)
                for j in [-73,-52]:box(a,j,a+13,j+10)
        box(-23,-39,42,0,teal)
        oval(48,-31,26,31,red)
        for i in range(4):box(-16+13*i,-30,-10+13*i,-14)
        poly([(38,-52),(57,-52),(48,-35),(58,-35),(36,-9),(42,-29),(33,-29)],gold)
    elif k=='boneyard':
        box(-77,-66,-24,-16,red)
        box(-84,-73,-18,-64)
        box(-66,-55,-44,-34,teal)
        box(-33,-46,57,-13,teal)
        poly([(32,-46),(28,-77),(52,-77),(47,-46)],ink)
        box(-79,-24,68,-15,red)
        for a in [-58,-20,18,54]:
            oval(a,-9,16,16,cream)
            oval(a,-9,6,6,red)
        line([(-58,-9),(16,-9)],ink,5)
        for a,b,r in [(39,-82,7),(21,-90,9),(-3,-94,13)]:oval(a,b,r,r*.7)
    elif k=='paluxy':
        for a in [-1,1]:
            poly([(a*89,1),(a*82,-73),(a*40,-78),(a*43,-50),(a*24,-41),(a*31,1)],red)
            for j in range(3):line([(a*75,-19-12*j),(a*41,-16-12*j)],gold,4)
            line([(a*48,-86),(a*48,-50)],ink,6)
        for i in range(-42,45,12):line([(i,-55-i*i/90),(i,-35-i*i/90)],ink,3)
        for j in [-55,-35]:line([(i,j-i*i/90) for i in range(-48,49)],ink,4)
    elif k in ['cavern','fort_hood']:
        poly([(-91,0),(-65,-42),(-36,-50),(-21,-72),(38,-73),(68,-29),(83,0)],red)
        for h in [-48,-34,-21]:line([(-56,h),(46,h)],gold,4)
        poly([(-36,0),(-27,-36),(6,-52),(30,-36),(45,0)],ink)
        if k=='fort_hood':
            box(-37,-44,38,0,teal)
            for j in range(4):line([(-27,-9*j-6),(28,-9*j-6)])
        else:
            for i in [-12,9]:oval(i,-20,6,3,gold)
    elif k=='carswell':
        poly([(-91,-26),(-18,-41),(-1,-89),(16,-42),(88,-24),(18,-24),(10,-9),(26,1),(-23,1),(-11,-9),(-17,-25)],cream)
        line([(0,-77),(0,-16)],red,6)
    elif k=='cota':
        line([(-44,0),(-22,-86)],ink,6)
        for a in range(5):
            for b in range(3):
                u,v=a*17-22-b*4,b*16-85+6*sin(a)
                poly([(u,v),(u+17,v),(u+13,v+17),(u-4,v+17)],ink if (a+b)%2 else cream)
    elif k=='nukees':
        for a in [-37,37]:oval(a,-63,17,18,red)
        oval(0,-40,48,45,red)
        for i in [-17,17]:oval(i,-47,7,11,ink)
        oval(0,-21,37,20,cream)
        oval(0,-30,12,7,ink)
        for i in [-12,0]:box(i,-16,i+12,5)
    else:
        box(-71,-43,71,0,red)
        poly([(-85,-40),(-63,-61),(54,-61),(84,-40)],teal)
        for a in [-59,-42,25,43]:box(a,-34,a+13,-15)
        box(-17,-33,17,0,ink)
        if k=='stockyards':
            for j in [-1,1]:poly([(0,-62),(50*j,-74),(73*j,-93),(57*j,-65),(11*j,-42)],cream)
        if k=='gruene':
            line([(9,-36),(9,-82),(30,-70)],ink,6)
            oval(-2,-36,13,9,cream)
        else:star(0,-59,19)
