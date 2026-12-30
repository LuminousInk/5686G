"""Hand-fabricated foundry apparel, helmet and fuel bungs."""
from pathlib import Path
from math import pi, sin, cos, tau
import sys

import numpy as np

from forge import Forge, IRON, STEEL, BRASS, RUST, RED, WALNUT, SOOT, IVORY, RUBBER, OCHRE, AMBER, COPPER, SAGE

SCORCH = ("503227",.71,.31)
MILLED = ("7c7773",.49,.73)
EMBER = ("a44925",.64,.43)
LAKE = ("365e56",.56,.36)
COTTON = ("a6947d",.89,.0)


def head_plate():
    g = Forge()
    # Flared upper edge in front of the smelter's filter hood.
    g.plank((0,-.022,.164),(0,.187,.165),(.17,.037),IRON,(.247,.038),.008)
    g.box((0,.164,.181),(.223,.018,.042),BRASS,.004)
    g.box((0,.109,.185),(.176,.079,.023),STEEL,.007)
    g.box((0,.109,.201),(.163,.067,.014),IRON,.007)
    g.box((0,.109,.211),(.143,.038,.009),("aa5721",.13,.36))
    for i in [-1,1]:
        g.plank((i*.086,.026,.167),(i*.122,.115,.045),(.022,.147),SCORCH,bevel=.009)
        g.cylinder((i*.075,.031,.156),(i*.075,.031,.19),.031,RUST,segments=12)
        g.cylinder((i*.075,.031,.184),(i*.075,.031,.201),.025,MILLED)
        g.cylinder((i*.075,.031,.196),(i*.075,.031,.203),.019,IRON)
        for y in [.067,.15]:
            g.cylinder((i*.085,y,.18),(i*.085,y,.203),.005,BRASS,segments=6)
    for i in range(4):
        g.box((0,.004+i*.014,.187),(.074,.008,.016),STEEL,.002)
    return g


def cuirass():
    g = Forge()
    for side in [-1,1]:
        g.plank((side*.147,-.17,.159),(side*.139,.14,.171),(.091,.036),WALNUT,bevel=.01)
        g.plank((side*.148,.122,.16),(side*.202,.174,-.029),(.121,.046),IRON,bevel=.013)
        g.bead((side*.24,.112,.026),(.143,.106,.174),MILLED,9,13)
        for y in range(3):
            g.bead((side*(.241+y*.026),.094-y*.038,.012),(.154,.069,.18),IRON if y!=1 else RUST,6,12)
    for j in range(4):
        y = -.235+j*.077
        z = .22+.012*sin(pi*j/3)
        g.plank((-.168,y,z-.067),(.0,y,z),(.026,.091),SCORCH if j%2 else MILLED,bevel=.008)
        g.plank((.0,y,z),(.168,y,z-.067),(.026,.091),SCORCH if j%2 else MILLED,bevel=.008)
        for side in [-1,1]:
            g.cylinder((side*.095,y,z-.046),(side*.095,y,z-.016),.009,BRASS,segments=6)
    # Pressure dial, two brass pass-throughs and a hose to the hot tank.
    g.cylinder((0,.048,.19),(0,.048,.229),.069,IRON,segments=15)
    g.cylinder((0,.048,.224),(0,.048,.239),.061,BRASS,segments=15)
    g.cylinder((0,.048,.236),(0,.048,.241),.052,IVORY,segments=15)
    g.cylinder((0,.048,.244),(.028,.074,.244),.003,RED,segments=6)
    for i in range(9):
        a = (i-1)*pi/6
        g.bead((.041*cos(a),.048+.041*sin(a),.242),(.003,.003,.002),SOOT,3,5)
    for side in [-1,1]:
        x = side*.102
        g.cylinder((x,-.301,-.217),(x,.239,-.217),.105,SCORCH,segments=12)
        for y in [-.282,-.14,.058,.204]:
            g.cylinder((x,y,-.217),(x,y+.029,-.217),.114,MILLED,segments=12)
        g.cylinder((x,.225,-.217),(x,.278,-.217),.047,BRASS)
        route = [(x,.245,-.217),(x,.307,-.19),(side*.183,.293,-.088),
                 (side*.216,.232,.007),(side*.218,.218,.101),(side*.136,.106,.196),(side*.051,.04,.191)]
        for a,b in zip(route,route[1:]):
            g.cylinder(a,b,.019,RUBBER,segments=7,bevel=0.)
            g.bead(a,(.022,.022,.022),BRASS,4,7)
    return g


def gauntlet():
    g = Forge()
    g.cylinder((0,.112,0),(0,.229,0),.08,MILLED,end=.067,segments=9)
    for y,r in [(.113,.087),(.148,.082),(.213,.077)]:
        g.cylinder((0,y,0),(0,y+.022,0),r,IRON,segments=9)
    for j in range(6):
        x,z = cos(j*tau/6)*.069,sin(j*tau/6)*.069
        g.cylinder((x,.157,z),(x*1.11,.216,z*1.11),.016,EMBER,segments=6)
    return g


def knuckles():
    # Separate from the bracer so the worker can turn a palm up under the rim.
    g = Forge()
    g.cylinder((0,-.013,0),(0,.031,0),.055,SCORCH,segments=10,end=.047)
    g.cylinder((0,.012,0),(0,.025,0),.054,BRASS,segments=10,end=.053)
    g.plank((0,.013,-.034),(0,.104,-.034),(.074,.031),MILLED,(.112,.042),.011)
    for side in [-1,1]:
        g.cylinder((side*.023,.04,-.048),(side*.023,.04,-.057),.008,BRASS,segments=6)
        g.plank((side*.036,.061,-.026),(side*.053,.109,.005),(.021,.024),IRON,bevel=.006)
    for k in range(4):
        x = (k-1.5)*.027
        g.plank((x,.081,-.04),(x,.126,-.018),(.026,.05),IRON,(.026,.058),.006)
        g.plank((x,.098,-.066),(x,.116,-.055),(.023,.009),RUST,bevel=.003)
    return g


def fuel():
    g = Forge()
    g.cylinder((0,.01,0),(0,.89,0),.302,EMBER,segments=19)
    for y in [.021,.282,.609,.858]:
        g.cylinder((0,y,0),(0,y+.029,0),.32,IRON if y<.1 else MILLED,segments=19)
    g.cylinder((0,.384,0),(0,.515,0),.307,OCHRE,segments=19)
    for j in range(20):
        a = j*tau/20
        p = (.305*cos(a),.385,.305*sin(a))
        q = (.305*cos(a+.142),.513,.305*sin(a+.142))
        g.plank(p,q,(.051,.026),IRON,bevel=.003)
    for sign in [-1,1]:
        g.cylinder((sign*.206,.887,0),(sign*.206,.917,0),.057,BRASS)
        g.cylinder((sign*.206,.911,0),(sign*.206,.92,0),.046,IRON,segments=6)
    g.cylinder((-.206,.914,0),(-.09,1.047,.056),.017,RUBBER)
    return g


def badge():
    g = Forge()
    # Cast brass band from an obsolete section foreman's cap.
    g.bead((0,.189,-.012),(.115,.063,.135),LAKE,7,16)
    g.bead((0,.155,.073),(.117,.015,.125),WALNUT,5,16)
    g.cylinder((0,.151,.004),(0,.166,.004),.112,IRON,segments=15)
    g.bead((0,.163,.015),(.113,.012,.125),BRASS,4,16)
    g.bead((0,.188,.123),(.032,.026,.011),BRASS,6,10)
    g.box((0,.188,.133),(.031,.007,.005),IVORY)
    g.box((0,.188,.133),(.007,.029,.005),IVORY)
    return g


def dressing():
    g = Forge()
    for i in range(4):
        y = .111+i*.021
        drift = .003 if i!=1 else -.004
        a,b = np.array((drift,y,0)), np.array((-drift,y+.029,0))
        g.cylinder(a,b,.063-i*.003,COTTON if i!=1 else RUST,segments=11,end=.061-i*.003)
    return g


def lantern():
    g = Forge()
    # A hollow handle spans the gap from the cap to the carrier's hand.
    g.cylinder((0,0,0),(0,.051,0),.082,IRON,end=.067,segments=14)
    g.cylinder((0,.018,0),(0,.032,0),.082,BRASS,segments=14)
    g.cylinder((0,.049,0),(0,.062,0),.072,STEEL,segments=14)
    g.bead((0,.122,0),(.060,.085,.060),("fac151",.24,.0),9,13)
    for i in range(6):
        a = tau*i/6
        x,z = .066*cos(a),.066*sin(a)
        g.cylinder((x,.055,z),(x,.191,z),.003,IRON,segments=6,bevel=0.)
    g.cylinder((0,.184,0),(0,.201,0),.074,BRASS,segments=14)
    g.cylinder((0,.201,0),(0,.23,0),.062,IRON,end=.036,segments=14)
    g.cylinder((0,.228,0),(0,.237,0),.037,STEEL,segments=12)
    for side in [-1,1]:
        points = [(side*.054,.179,0),(side*.092,.218,0),(side*.09,.284,0),
                  (side*.065,.316,0),(side*.038,.339,0),(0,.343,0)]
        for a,b in zip(points,points[1:]):
            g.cylinder(a,b,.004,STEEL,segments=7,bevel=0.)
        g.bead((side*.069,.185,0),(.012,.012,.012),BRASS,4,8)
    g.cylinder((-.036,.343,0),(.036,.343,0),.009,WALNUT,segments=8)
    return g


if __name__=="__main__":
    for name, prop in [("weld",head_plate),("boiler",cuirass),("glove",gauntlet),("fuel",fuel),
                       ("cap",badge),("dressing",dressing),("lantern",lantern),("knuckles",knuckles)]:
        prop().save(Path(sys.argv[1])/(name+".glb"))
