"""Four distinct feral breeds, built around a mammal skeleton in metres."""
import numpy as np

from anatomy import Animal
from pelt import Pelt
from forge import IRON, BRASS, AMBER, RED, STEEL, FANG, OCHRE, IVORY, SOOT

DARK = ("342a25",.81,.02)
HAIR = ("553d2e",.92,.02)
MOUTH = ("682c29",.71,.02)
PALATE = ("974840",.48,.0)
IRIS = ("9a6e40",.24,.01)
HAZEL = ("ba9146",.25,.02)
MUFFLE = ("42302e",.51,.01)
EYE = ("170f13",.14,.0)
HORN = ("b58d64",.65,.03)
SHADOW = ("201b1b",.89,.0)
PALE = ("c6946d",.79,.0)
IRONWOOD = ("5c4636",.73,.06)

# Scale, lateral build, trunk, mane, legs.
TYPES = {
    "stalker":(.934,.85,("816557",.88,.0),("594437",.87,.01),("7d523a",.87,.0)),
    "marauder":(1.40,1.31,("685243",.88,.01),DARK,("654237",.88,.0)),
    "tyrant":(1.96,1.40,("51443a",.88,.0),("392d29",.90,.0),("46312b",.88,.0)),
    "longtooth":(1.13,1.12,("7c6756",.91,.0),DARK,("645245",.88,.0)),
}


def limb(g, side, front, mass, coat, hooved):
    suffix = ("L" if side==1 else "R")+("F" if front else "H")
    shoulder, elbow, paw = ["Upper"+suffix,"Lower"+suffix,"Foot"+suffix]
    pastern = "Pastern"+suffix
    anchor = "Chest" if front else "Root"
    x = side*.152*mass
    # Front elbow points back. Hind knee points forward and the hock folds back.
    root = g.joint_at(shoulder,anchor,[x,.797,.335] if front else [x,.705,-.405])
    joint = g.joint_at(elbow,shoulder,[x*1.03,.505,.151] if front else [x*1.04,.462,-.196])
    heel = g.joint_at(pastern,elbow,[x*1.05,.209,.397] if front else [x*1.08,.219,-.555])
    foot = g.joint_at(paw,pastern,[x*1.08,.079,.413] if front else [x*1.1,.079,-.454])
    pole = [side*.15,0,-1 if front else 1]
    phase = (.03 if side==1 else .18) if front else (.54 if side==1 else .68)
    g.legs.append([shoulder,elbow,pastern,paw,pole,phase])
    r = mass*(.94 if front else .91)
    g.loft([
        (*root+[0,.135,0],.089*r,.109*r),
        (*root,.137*r,.168*r),
        (*(root*.49+joint*.51),.117*r,.154*r),
        (*(root*.21+joint*.79),.088*r,.111*r),
        (*joint,.078*r,.084*r),
        (*(joint*.78+heel*.22),.071*r,.084*r),
        (*(joint*.42+heel*.58),.051*r,.056*r),
        (*heel,.062*r,.064*r),
        (*(heel*.42+foot*.58),.044*r,.050*r),
        (*foot,.052*r,.054*r),
    ],coat,n=12,joints=[
        (anchor,shoulder,.40), (anchor,shoulder,.76), shoulder, (shoulder,elbow,.24),
        (shoulder,elbow,.5), (elbow,shoulder,.17), elbow, (elbow,pastern,.54),
        pastern, (pastern,paw,.48)])
    a,b,c = foot
    if hooved:
        g.bead(foot+[0,-.019,0],(.072*r,.065,.071*r),DARK,5)
        for s in [-1,1]:
            u = a+s*.029*r
            g.loft([(u,.087,c+.018,.031*r,.036*r),(u,.041,c+.039,.033*r,.072*r),
                    (u+s*.005,.003,c+.044,.034*r,.084*r)],IRONWOOD,n=9)
        g.lock(heel+[0,-.042,-.026],heel+[0,-.078,-.075],.025*r,DARK)
    else:
        g.loft([(*foot+[0,-.005,-.026],.066*r,.049),
                (*foot+[0,-.017,.022],.078*r,.058),
                (*foot+[0,-.033,.092],.074*r,.042)],coat,skin=True)
        for j in range(-1,2):
            u = a+j*.045*r
            g.bead((u,.032,c+.105-.016*abs(j)),(.029*r,.032,.046*r),DARK,4,7)
            g.lock((u,.035,c+.123-.014*abs(j)),(u+.008*j,.005,c+.161-.014*abs(j)),.013,HORN)


def markings(g,color,mane,mass,h):
    g.use("Chest")
    for sign in [-1,1]:
        x = sign*mass
        if h=="marauder":
            # Heavy hide wrinkles over a boar's shield.
            for j in range(5):
                z = .43-j*.054
                g.arc([(x*.13,1.,z-.1),(x*.212,.94,z-.07),(x*.255,.815,z),
                       (x*.224,.684,z+.078)], [.026,.043,.042,.016],color,7,(0,0,1),skin=True)
        if h=="tyrant":
            g.fringe((x*.13,.571,.39),(x*.156,.523,.286),(sign*.024,-.088,.028),.024,28,mane,.011)
        if h!="longtooth":
            for i in range(14):
                z=.498-.041*i
                y=.976-.32*max(.27-z,0)
                amount=.127 if h=="marauder" else .076 if h=="tyrant" else .097
                g.fringe((x*.052,y,z),(x*.014,y+.03,z),(.018*sign,amount,-.082),.022,7,mane,.009)
    g.use("Root")
    if h=="marauder":
        g.fringe((0,.878,-.31),(0,.819,-.51),(0,.087,-.109),.023,26,mane,.01)


def face(g, breed, coat, mane, bulk):
    bull, hog = breed=="tyrant", breed=="marauder"
    tooth = breed=="longtooth"
    h = .977 if bull else .775 if hog else .928
    p = .852 if bull or hog else .883
    w = .156 if bull else .153 if hog else .142 if tooth else .132
    s = .246 if bull else .294 if hog else .173 if tooth else .254
    drop = .176 if bull else .075 if hog else .016 if tooth else 0.
    lip = .91 if bull else .74 if hog else .76 if tooth else .556
    g.joint_at("Head","Neck",[0,h-.025,p-.126])
    g.loft([(0,h-.012,p-.203,w*.71,.116),(0,h,p-.119,w,.144),
            (0,h+.013,p,w*1.04,.151),(0,h-.025-drop*.26,p+.087,w*.876,.121),
            (0,h-.070-drop*.63,p+s*.71,w*(lip+.055),.098 if bull or hog else .077),
            (0,h-.084-drop,p+s,w*lip,.077 if bull or hog else .059)],
           coat,n=16,sub=2,skin=True)
    # Gum line and mandible are independent of the upper fangs.
    g.joint_at("Jaw","Head",[0,h-.117,p+.008])
    g.loft([(0,h-.12,p-.014,w*.84,.088),(0,h-.164-drop*.37,p+.087,w*.72,.065),
            (0,h-.162-drop*.84,p+s*.81,w*lip*.89,.040),(0,h-.151-drop,p+s*.96,w*lip*.69,.028)],
           coat,n=12,sub=2)
    g.arc([(0,h-.117,p+.019),(0,h-.145-drop*.55,p+s*.59),(0,h-.119-drop*.91,p+s*.94)],
          [.057,.072 if hog or bull else .055,.039],MOUTH if not bull else DARK)
    if not bull:
        g.bead((0,h-.116-drop*.67,p+s*.69),(w*.42,.022,s*.24),PALATE)
    for side in [-1,1]:
        if hog:
            g.arc([(side*w*.57,h-.223,p+s*.55),(side*w*.91,h-.197,p+s*.7),
                   (side*w*1.12,h-.11,p+s*.769),(side*w*1.21,h-.034,p+s*.737),
                   (side*w*1.11,h+.005,p+s*.702)], [.044,.042,.034,.023,.001],FANG,10)
        elif not bull:
            g.lock((side*w*.35,h-.152,p+s*.82),(side*w*.39,h-.064,p+s*.874),.017,IVORY,n=6)
    g.use("Head")
    g.bead((0,h-.079-drop,p+s+.035),(.133 if bull else .094 if hog else .054,.074 if hog or bull else .037,.044),
           IRONWOOD if hog else MUFFLE if bull else SHADOW,8,14)
    for side in [-1,1]:
        g.bead((side*(.059 if bull else .036 if hog else .025),h-.078-drop,p+s+.073),
               (.021,.023,.009) if bull or hog else (.011,.013,.006),SHADOW,5,9)
        x = w*side
        k = x*.839 if bull or hog else x*.762
        v = h+.024
        g.bead((k,v,p+.073),(.039,.024,.037),SHADOW)
        g.bead((k+side*.023,v,p+.091),(.015,.013,.015),HAZEL if tooth else IRIS)
        g.bead((k+side*.031,v,p+.099),(.008,.009,.008),EYE,6,9)
        g.bead((k+side*.033,v+.006,p+.105),(.003,.003,.003),IVORY,3,5)
        # Protective eyebrow ridges, with a crease down the bridge of the nose.
        g.arc([(x*.99,h+.062,p-.041),(x*.852,h+.079,p+.058),
               (x*.582,h+.048,p+.118),(x*.482,h+.009,p+.186)],
              [.021,.032,.019,.012],mane,7,(0,1,0),skin=True)
        if bull:
            # Horn sheaths lighten from the rough base and darken at worn tips.
            start = len(g.vertices)
            g.arc([(x*.54,h+.097,p-.04),(x*1.54,h+.115,p-.051),(x*2.77,h+.135,p-.018),
                   (x*3.53,h+.187,p+.052),(x*3.94,h+.289,p+.133),(x*4.13,h+.398,p+.201)],
                  [.082,.067,.049,.037,.022,.001],IVORY,12,(0,1,0),5)
            for j in range(start,len(g.vertices)):
                row = list(g.vertices[j])
                u = (j-start)//12/25
                wear = min(.96, .38+u*1.7, .26+3.8*(1.-u))
                row[6:9] = np.multiply(row[6:9],wear+.046*np.sin(u*78))
                g.vertices[j] = tuple(row)
            g.fringe((x*.47,h+.115,p+.07),(0,h+.133,p+.044),(side*.019,.025,.046),.019,28,mane,.012)
        elif not hog:
            width = .716 if tooth else .495
            g.arc([(x*width,h-.1,p+s*.78),(x*(width+.061),h-.158,p+s*.83),
                   (x*width,h-(.301 if tooth else .182),p+s*.72)], [.025,.019,.001],FANG,8)
            g.fringe((x*.94,h-.036,p+.062),(x*.85,h-.059,p-.04),(side*.037,-.039,-.073),.012,27,coat,.012)
    if bull:
        g.fringe((0,h-.222,p+.091),(0,h-.166,p-.11),(0,-.107,-.061),.026,52,mane,.014)
        # An abandoned brass halter ring, bent by use.
        theta = np.linspace(0,2*np.pi,17)
        g.arc([(np.sin(t)*.054,h-.127-drop+np.cos(t)*.067,p+s+.065) for t in theta],
              [.008]*17,BRASS,7,(0,0,1),1)
    for side, label in [(-1,"EarR"),(1,"EarL")]:
        x = w*side
        u = 2.12 if bull else 1.51 if not tooth else 1.26
        v = -.133 if bull else .157 if hog else .099 if tooth else .191
        g.joint_at(label,"Head",[x*.66,h+.076,p-.046])
        g.loft([(x*.66,h+.062,p-.05,.06,.062),(x*1.13,h+.073+v*.29,p-.076,.061,.046),
                (x*(u-.12),h+.056+v*.72,p-.11,.047,.028),(x*u,h+.054+v,p-.137,.002,.004)],
               mane,n=8,hint=(0,1,0),sub=2,skin=True)
        g.loft([(x*.88,h+.092,p-.012,.038,.013),(x*1.19,h+.086+v*.47,p-.029,.035,.014),
                (x*(u-.092),h+.058+v*.83,p-.085,.019,.009)],PALE,n=7,hint=(0,0,1),sub=2)
        if bull and side==1:
            g.box((x*1.64,h-.061,p-.028),(.059,.089,.009),OCHRE)
            g.bead((x*1.64,h-.033,p-.019),(.009,.009,.007),BRASS,4,6)


def stock(name):
    scale, m, coat, mane, leg = TYPES[name]
    g = Animal(name,scale)
    g.pelt = Pelt(g)
    g.joint_at("Root",None,[0,.685,-.293])
    g.joint_at("Chest","Root",[0,.709,.153])
    gut = .081 if name=="marauder" else .054 if name=="tyrant" else 0.
    g.loft([(0,.711,-.661,.09*m,.103),(0,.718,-.548,.201*m,.212),
            (0,.716,-.387,.23*m,.238),(0,.723,-.246,.206*m,.217),
            (0,.735-gut*.5,-.093,.196*m,.21+gut),(0,.739-gut*.4,.063,.223*m,.263+gut*.81),
            (0,.748,.183,.24*m,.305),(0,.756,.288,.247*m,.314),
            (0,.762,.379,.236*m,.318),(0,.775,.476,.203*m,.265),
            (0,.809,.59,.159*m,.184)],coat,n=18,joints=[
        "Root","Root","Root","Root",("Root","Chest",.32),("Root","Chest",.7),
        "Chest","Chest","Chest","Chest","Chest"])
    g.joint_at("Neck","Chest",[0,.837,.45])
    y = .807 if name=="marauder" else .908
    g.loft([(0,.818,.357,.184*m,.238),(0,.882,.449,.211*m,.244),
            (0,y,.558,.176*m,.205),(0,y,.71,.128*m,.147)],
           coat,n=12,joints=[("Chest","Neck",.15),("Chest","Neck",.52),"Neck","Neck"])
    face(g,name,coat,mane,m)
    markings(g,coat,mane,m,name)
    hooved = name in ["tyrant","marauder"]
    for sign in [-1,1]:
        for front in [True,False]:
            limb(g,sign,front,m,leg,hooved)
    prev = "Root"
    start = np.array([0.,.81,-.554])
    width = .033 if hooved else .069
    for i,delta in enumerate([[0,-.038,-.177],[.012,-.156,-.107],[.032,-.178,-.054],[.067,-.11,-.103]]):
        label = "Tail"+str(i)
        end = start+np.asarray(delta)
        g.joint_at(label,prev,start)
        g.arc([start,start+.54*(end-start),end],[width,width*(1.08 if i else .92),
              width*(.27 if i==3 else .88)],mane if i>=2 else coat,9,skin=True)
        if not hooved or i==3:
            g.fringe(start,end,(.026,-.081,-.065),.024,14,mane)
        prev,start = label,end
    g.pelt.build(coat)
    return g
