"""Stationary county cruiser, courier motorcycle and loose salvage tire."""
from finish import Model, SIDES, sin, cos, pi


def spare():
    m = Model()
    for y in [.077,.173]:
        m.ring((0,y,0),.26,.076,'rubber',(90,0,0),40)
    for i in range(40):
        a = i*pi/20
        for side in SIDES:
            m.box((.337*sin(a),.125+.053*side,.337*cos(a)),(.048,.111,.022),'black',
                  (0,i*9,side*16))
    for y in [.035,.215]:
        m.ring((0,y,0),.222,.012,'iron',(90,0,0))
    return m


def bike():
    m = Model()
    for s in SIDES:
        z = s*.77
        m.ring((0,.35,z),.275,.075,'rubber')
        m.ring((0,.35,z),.207,.022,'chrome')
        m.bar((-.115,.35,z),(.115,.35,z),.092,'iron',20)
        for i in range(16):
            a = i*pi/8
            m.bar((0,.35,z),(0,.35+.21*sin(a),z+.21*cos(a)),.006,'chrome',5)
        for i in range(-5,6):
            a = i*.2
            m.box((0,.35+.391*cos(a),z+.391*sin(a)),(.19,.042,.089),
                  'olive',(i*11.46,0,0))
    for s in SIDES:
        x = s*.126
        m.bar((x,.35,.77),(x,1.07,.405),.033,'chrome')
        m.bar((x,.35,.77),(x,.605,.64),.045,'iron')
        m.bar((x,.35,-.77),(x,.31,.205),.036,'rust')
        m.bar((x,.35,-.77),(x,.715,-.54),.027,'chrome')
        m.bar((x,.31,.205),(x,.92,.39),.033,'olive')
        m.bar((x,.68,-.54),(x,.32,0),.042,'olive')
        m.box((s*.227,.6,-.71),(.182,.31,.43),'leather',bevel=.05)
        m.box((s*.228,.737,-.71),(.19,.085,.44),'ochre',bevel=.017)
        m.box((s*.324,.635,-.71),(.016,.18,.18),'white',label='06')
        m.bar((s*.18,.35,.09),(s*.233,.29,-.89),.05,'chrome')
        m.bar((s*.16,1.01,.443),(s*.409,1.097,.32),.022,'iron')
        m.bar((s*.29,1.06,.36),(s*.403,1.097,.32),.035,'black')
        m.bar((s*.26,1.06,.39),(s*.34,1.19,.42),.01,'chrome')
        m.bar((s*.34,1.19,.42),(s*.34,1.19,.45),.059,'iron',16)
        for i in range(8):
            m.box((s*.1,.42+.033*i,.05),(.16,.022,.31),'iron' if i%2 else 'chrome')
    m.box((0,.347,-.066),(.37,.25,.41),'black',bevel=.06)
    m.bar((-.206,.42,-.09),(.206,.42,-.09),.137,'iron',20)
    m.box((0,.789,.169),(.427,.264,.552),'olive',(-12,0,0),.093)
    m.box((0,.745,-.354),(.39,.131,.57),'leather',bevel=.057)
    m.bar((0,.939,.456),(0,.939,.656),.134,'iron',20)
    m.bar((0,.939,.651),(0,.939,.676),.114,'light',20)
    m.box((0,.696,-1.024),(.132,.066,.072),'red')
    return m


def cruiser():
    m = Model()
    # Long hood, ivory roof and wheel spats. Nose points along local +Z.
    m.box((0,.46,0),(1.65,.29,4.78),'black',bevel=.1)
    m.box((0,.827,0),(1.91,.545,4.98),'teal',bevel=.108)
    m.box((0,1.083,1.39),(1.8,.16,2.04),'teal',(3,0,0),.065)
    m.box((0,1.065,-1.925),(1.832,.155,1.03),'white',bevel=.048)
    m.box((0,1.304,-.298),(1.668,.65,2.567),'glass',bevel=.205)
    m.box((0,1.594,-.32),(1.645,.141,2.05),'white',bevel=.069)
    m.box((0,1.704,-.155),(1.41,.076,.304),'black',bevel=.025)
    for s in SIDES:
        x = s*.85
        m.box((x,.774,0),(.229,.56,2.28),'white',bevel=.025)
        m.box((s*.976,.787,.421),(.018,.285,.83),'teal',label='BELL   06')
        m.box((s*.97,.933,-.073),(.016,.34,.018),'black')
        for z in [-.886,.052]:
            m.box((s*.97,.994,z),(.043,.033,.19),'chrome')
        m.box((s*.969,.61,0),(.034,.043,4.685),'chrome')
        m.box((s*.839,1.342,-.272),(.054,.484,.078),'iron')
        for end in SIDES:
            m.bar((s*.819,1.099,-.32+end*1.31),(s*.76,1.592,-.32+end*.954),.048,'white')
            z = end*1.632
            m.bar((s*.754,.408,z),(s*.972,.408,z),.408,'rubber',32)
            m.bar((s*.972,.408,z),(s*.994,.408,z),.238,'chrome',24)
            m.bar((s*.986,.408,z),(s*.999,.408,z),.145,'iron',16)
            for i in range(10):
                a = (i+.5)*pi/10
                m.box((s*.94,.408+.46*sin(a),z+.46*cos(a)),(.103,.074,.15),
                      'teal',(-9-i*18,0,0),.014)
        m.box((s*.49,1.8,-.155),(.433,.183,.258),'blue' if s<0 else 'red',bevel=.043)
        m.box((s*.918,1.23,.77),(.158,.118,.21),'chrome',bevel=.04)
        m.box((0,.458,s*2.499),(1.933,.168,.2),'chrome',bevel=.038)
        m.box((0,.486,s*2.592),(.432,.136,.016),'ochre',label='TX  614')
        m.box((s*.724,.85,-2.48),(.294,.125,.07),'red',bevel=.022)
        for x in [.62,.831]:
            m.bar((s*x,.87,2.415),(s*x,.87,2.509),.105,'chrome',16)
            m.bar((s*x,.87,2.504),(s*x,.87,2.526),.087,'light',16)
    m.box((0,.823,2.492),(.969,.33,.039),'black')
    for i in range(6):
        m.box((0,.695+i*.05,2.522),(.95,.019,.021),'chrome')
    m.bar((-.745,1.12,-2.052),(-.745,1.864,-2.225),.011,'iron')
    return m
