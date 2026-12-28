"""Night Cutout and impound fixtures."""
from finish import SIDES, Model


def mast():
    m = Model()
    for x in SIDES:
        for z in SIDES:
            m.box((x*1.23,.19,z*1.23),(.54,.38,.54),'iron',bevel=.035)
            m.bar((x*1.23,.3,z*1.23),(x*.26,15.6,z*.26),.079,'rust')
    for i in range(10):
        y = .35+1.52*i
        r = 1.23-.097*i
        for side in SIDES:
            for swap in [False,True]:
                def at(a,h):
                    p = [a*(r-.097*h),y+1.52*h,side*(r-.097*h)]
                    return p[::-1] if swap else p
                m.bar(at(-1,0),at(1,0),.047,'iron')
                for a in SIDES:
                    m.bar(at(a,0),at(-a,1),.034,'rust' if i<7 else 'white',6)
    for x in SIDES:
        m.bar((x*.2,.7,1.33),(x*.2,15.4,.39),.034,'iron')
    for i in range(46):
        m.bar((-.2,.82+i*.31,1.32-i*.02),(.2,.82+i*.31,1.32-i*.02),.022,'chrome')
    for y in [11,13,15.5]:
        m.box((0,y,0),(2.98,.16,.24),'red')
        for s in SIDES:
            m.bar((s*.31,y-.83,0),(s*1.3,y,0),.05,'rust')
            for i in range(4):
                m.bar((s*1.34,y+.1+i*.08,0),(s*1.34,y+.15+i*.08,0),.105,'teal')
    m.bar((0,15.45,0),(0,16.83,0),.075,'chrome')
    m.bar((0,16.7,0),(0,17,0),.15,'red')
    m.box((0,2.9,1.23),(1.14,.69,.05),'ochre',label='BELL|K-14')
    return m


def screen():
    m = Model()
    for x in [-4.91,-2.5,0,2.5,4.91]:
        m.box((x,1.5,0),(.17,3,.35),'rust',bevel=.016)
    for i in range(40):
        x = -4.875+i*.25
        h = 2.53+((i*13)%7)*.055
        color = ['olive','teal','iron','rust'][i//10]
        m.box((x,h/2,0),(.25,h,.09),color)
        m.box((x+.09,h/2,.055),(.045,h,.065),'rust' if i%5==0 else color)
    for s in SIDES:
        for y in [.28,2.53]:
            m.box((0,y,s*.113),(10,.115,.084),'iron')
        m.box((0,1.64,s*.15),(2.45,.85,.046),'white',label='BELL CO.|NIGHT SHIFT')
    for i in range(4):
        m.bar((-4.9+2.46*i,.3,-.12),(-2.5+2.46*i,2.5,-.12),.052,'rust')
    return m


def dynamo():
    m = Model()
    for x in SIDES:
        m.box((x*.28,.05,0),(.11,.10,.6),'black')
        for z in SIDES:
            m.bar((x*.32,.08,z*.26),(x*.32,1.15,z*.26),.027,'iron')
        m.bar((x*.32,1.15,-.26),(x*.32,1.15,.26),.028,'iron')
    m.box((0,.42,0),(.56,.66,.48),'iron',bevel=.04)
    m.box((0,.92,0),(.59,.37,.5),'ochre',bevel=.045)
    m.box((0,.94,.254),(.52,.25,.02),'black',label='DC   24 V')
    for i in range(8):
        m.box((0,.22+.062*i,.252),(.43,.026,.031),'chrome')
    m.bar((-.21,1.08,-.1),(-.21,1.3,-.1),.062,'rust')
    m.bar((.16,1.08,0),(.16,1.15,0),.08,'red')
    for s in SIDES:
        m.bar((s*.28,.48,0),(s*.3,.48,0),.18,'black',24)
        m.ring((s*.31,.48,0),.16,.012,'chrome')
    return m


def case(leads):
    m = Model()
    paint = 'teal' if leads else 'red'
    m.box((0,.084,0),(.45,.168,.23),paint,bevel=.012)
    m.box((0,.176,0),(.45,.035,.23),'iron',bevel=.007)
    for s in SIDES:
        m.box((s*.139,.151,.116),(.04,.067,.013),'chrome')
        m.bar((s*.076,.19,0),(s*.076,.24,0),.009,'iron')
    m.bar((-.08,.24,0),(.08,.24,0),.012,'black')
    m.box((0,.086,.117),(.19,.072,.006),'white',label='LINE 06' if leads else 'TOOLS')
    if leads:
        for i in range(3):
            m.ring((-.14,.201+.015*i,.006),.068,.008,'ochre',(90,0,0),20)
        m.bar((-.1,.21,.06),(.12,.206,.085),.009,'ochre')
    return m


def notices():
    m = Model()
    for x in SIDES:
        m.box((x*1.84,.985,0),(.16,1.97,.19),'wood',bevel=.013)
        m.box((x*1.84,.07,0),(.24,.14,.48),'iron')
    for i in range(10):
        m.box((0,.61+.124*i,0),(3.78,.12,.13),'wood')
    for side in SIDES:
        m.box((0,1.74,.089*side),(3.64,.32,.05),'teal',label='BELL COUNTY   /   IMPOUND')
        for i in range(7):
            x = (i-3)*.485
            y = 1.08+(.055 if i%2 else -.02)
            m.box((x,y,.077*side),(.39,.56,.018),'paper' if i%3 else 'white',
                  (0,0,i*2-6),label='LOT|0'+str(i+1)+'|HOLD')
            m.box((x,y+.25,.1*side),(.023,.023,.015),'red')
    m.box((0,1.94,0),(4,.12,.49),'rust',bevel=.02)
    return m


def desk():
    m = Model()
    # Preserve the existing visible trim height under the tool case.
    m.box((0,.786,0),(1.4,.078,.7),'wood',bevel=.014)
    m.box((0,.67,0),(1.34,.15,.64),'teal')
    for s in SIDES:
        m.box((s*.48,.385,0),(.34,.725,.62),'teal',bevel=.02)
        for i in range(3):
            m.box((s*.48,.16+i*.207,.311),(.306,.184,.02),'olive')
            m.box((s*.48,.19+i*.207,.334),(.115,.022,.027),'chrome')
        for z in SIDES:
            m.box((s*.48,.03,z*.21),(.27,.06,.1),'black')
    m.box((0,.66,.33),(.47,.11,.02),'white',label='CLAIMS')
    m.box((.46,.829,0),(.28,.006,.38),'paper',(0,14,0))
    return m
