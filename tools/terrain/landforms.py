"""Bake a shared Terrain3D height field over the Texas survey. All dimensions are game metres.

Run survey.gd first. No Python or GIS dependency is needed by the game.
The source DEM and the rail and highway rights of way are protected.
"""
from pathlib import Path

from grade import excavate
from survey_lots import align
from weathering import write_field
import argparse
import json

import numpy as np
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates

ROOT = Path(__file__).resolve().parents[2]
WORLD = ROOT / 'src/world'
Z, X = np.mgrid[-7680:8704:8, -4800:3392:8].astype(np.float32)
# Fault traces follow the regional grain rather than tile or road boundaries.
# (height, shoulder width, centreline in depot-local X,Z). Intersecting beds
# share a cap rather than summing heights. Outliers are erosional remnants.
BEDS = [
    # Paluxy canyon and the tilted Comanche tableland
    (108, 245, [(-3800,-2730),(-3510,-3180),(-3570,-3535),(-3430,-3890),(-3510,-4250)]),
    (76, 133, [(-3335,-3385),(-3365,-3630),(-3270,-3830)]),
    (97, 232, [(-3030,-4070),(-2680,-4030),(-2520,-4250),(-2030,-4440)]),
    (57, 117, [(-2830,-3910),(-2630,-3980)]),
    (89, 184, [(-3130,-3060),(-2800,-3475),(-2500,-3390),(-2180,-3550)]),
    (54, 94, [(-2998,-3300),(-2960,-3500)]),
    (47, 83, [(-2460,-3560),(-2230,-3630)]),
    (64, 120, [(-2020,-4180),(-1840,-4080),(-1540,-4020)]),
    (44, 102, [(-1600,-3720),(-1290,-3510)]),
    (39, 113, [(-2840,-2800),(-2470,-3100),(-2170,-3080)]),
    # Glowing Metroplex approach and broken chalk rim
    (46, 175, [(-1340,-4690),(-980,-4390),(-650,-4380)]),
    (30, 100, [(-790,-4080),(-720,-3830)]),
    (55, 201, [(360,-5190),(0,-4060),(-240,-3690)]),
    (39, 130, [(-1210,-3230),(-970,-3070),(-790,-2780)]),
    # The railroad skirts the long back of the Balcones fault
    (77, 295, [(-3270,-2390),(-2500,-1790),(-2020,-1740),(-1540,-1150)]),
    (63, 185, [(-1750,-1100),(-1150,-1270),(-710,-700)]),
    (43, 164, [(-1130,-645),(-670,-210),(-698,410)]),
    (34, 138, [(-410,-1115),(-295,-955),(-410,-620)]),
    (17, 91, [(-173,-1050),(-148,-908)]),
    (41, 187, [(465,-1570),(305,-955),(475,-393),(405,265)]),
    (23, 117, [(151,-665),(180,-438)]),
    (56, 208, [(-970,439),(-840,987),(-582,1400),(-682,1960)]),
    (22, 94, [(-482,1270),(-520,1690)]),
    (32, 100, [(-154,1270),(-92,1440),(-137,1845)]),
    (54, 202, [(-519,2320),(-836,1940),(-1000,1500)]),
    (67, 310, [(-2810,60),(-1940,830),(-2060,1610),(-1480,2490)]),
    # The Austin bypass sits east of the escarpment
    (39, 127, [(934,1550),(773,2170),(1010,2630)]),
    (35, 149, [(1326,2700),(903,3700),(1070,4160)]),
    (79, 236, [(-860,2610),(-950,3170),(-646,3950),(-770,4530)]),
    (46, 183, [(-331,4330),(-493,4700),(-282,4960)]),
    (28, 96, [(259,4450),(308,4700),(184,4840)]),
    # Canyon Dam, the Guadalupe and the approach from the mission
    (98, 212, [(-1380,4710),(-977,4970),(-772,5120),(-400,5290)]),
    (66, 109, [(-696,5210),(-361,5460),(-154,5380)]),
    (89, 188, [(-1390,5870),(-861,5700),(-535,5920),(-470,6160)]),
    (55, 124, [(-1017,5090),(-966,5430),(-1097,5710)]),
    (60, 191, [(450,5430),(237,5850),(281,6490)]),
    (32, 91, [(72,6000),(-155,6360)]),
    (56, 263, [(-1690,6260),(-1100,6180),(-920,6500)]),
    # Low, broken shale ridges in the Scorch
    (43, 175, [(1455,5010),(1390,5480),(1660,5930)]),
    (29, 110, [(700,5810),(947,6150),(1080,6640)]),
    (39, 136, [(595,6780),(993,6980),(1220,7400)]),
    (25, 101, [(1676,6320),(1590,6670),(1800,7150)]),
    # Tablelands continue across the eastern divide behind the derricks.
    (105, 226, [(2300,6600),(2190,6885),(2050,7320),(2265,7540)]),
    (68, 189, [(2230,6253),(2002,6625),(1786,6820)]),
    (43, 123, [(1610,7370),(1410,7463),(1381,7630)]),
    (65, 138, [(1519,7790),(1800,7552),(2150,7395)]),
    (72, 149, [(-1990,7650),(-1750,7860),(-1420,8070)]),
    (65, 260, [(-1746,-7330),(-1090,-7184),(-927,-7280)]),
]


def ramp(a,b,v):
    t = np.clip((v-a)/(b-a),0,1)
    return t*t*(3-2*t)


def field(rng, period):
    # Continuous signed noise on a randomly shifted, rotated grid.
    angle = rng.uniform(0,np.pi)
    a,b = np.cos(angle)/period, np.sin(angle)/period
    uv = [a*Z+b*X+0.31, a*X-b*Z+0.17]
    table = rng.standard_normal((293,277),dtype=np.float32)
    return map_coordinates(table,uv,order=3,mode='grid-wrap').astype(np.float32)


def distance(x,z,points):
    d2 = np.full(x.shape,np.inf,np.float32)
    for (a,b),(c,d) in zip(points,points[1:]):
        u,v = c-a,d-b
        t = np.clip(((x-a)*u+(z-b)*v)/(u*u+v*v),0,1)
        np.minimum(d2,(x-a-u*t)**2+(z-b-v*t)**2,out=d2)
    return np.sqrt(d2)


def sandstone(x,z,flutes,grit):
    result = np.zeros_like(X)
    for height,width,path in BEDS:
        lo,hi = np.min(path,axis=0),np.max(path,axis=0)
        pad = int(2*width+245)
        sl = np.s_[max(0,(lo[1]-pad+7680)//8):(hi[1]+pad+7680)//8,
                   max(0,(lo[0]-pad+4800)//8):(hi[0]+pad+4800)//8]
        u = distance(x[sl],z[sl],path)/width
        # Slumped talus, a recessive bed, then resistant vertical caprock.
        w = u+flutes[sl]*.092+grit[sl]*.029
        rise = .28*ramp(1.5,.66,w)+.21*ramp(1.04,.80,w)
        rise += .38*ramp(.74,.61,w)+.13*ramp(.57,.28,w)
        cap = height*rise*(1.+.04*flutes[sl])
        np.maximum(result[sl],cap,out=result[sl])
    return result


def protection(survey,weathering):
    mask = np.ones_like(X,dtype=bool)
    for samples in survey['roads'].values():
        x,z = np.asarray(samples).T
        mask[np.rint((z+7680)/8).astype(int),np.rint((x+4800)/8).astype(int)] = False
    clearance = distance_transform_edt(mask).astype(np.float32)*8
    # Keep every vertex touched by the pavement / ballast and their aprons.
    protect = ramp(25,91,clearance)
    protect *= ramp(165,365,np.maximum(abs(X),abs(Z)))
    for x,z,_ in survey['rivers']:
        channel = z+42*np.sin((X-x)*.014)+7*np.sin((X-x)*.039)
        protect *= np.maximum(ramp(49,125,abs(Z-channel)),ramp(355,482,abs(X-x)))
    for x,z,w,l in [(-1430,-5745,1950,1065),(40,3380,1080,960),
                    (-60,-1920,900,780),(-890,6850,1080,900)]:
        r = np.hypot(np.maximum(abs(X-x)-w,0),np.maximum(abs(Z-z)-l,0))
        protect *= ramp(8,250+np.clip(weathering,-1.6,1.6)*68,r)
    sectors = json.loads((ROOT/'content/zones/sector_index.json').read_text())['sectors']
    for row in sectors:
        x,z = row['xz']
        pad = dict(wattz=209,cota=234,poseidon=178,nukees=194,eden=105,paluxy=99).get(row['id'],107)
        protect *= ramp(pad,pad+94,np.hypot(X-x,Z-z))
    return protect*ramp(0,450,np.minimum.reduce((X+4800,3384-X,Z+7680,8696-Z)))


def canyon_dam(heights):
    # Tie both wings to actual relief. The saddle against the downstream
    # wall is narrow, then widens into the bluffs beyond the intake.
    area = (abs(X+722) < 213) & (abs(Z-5358) < 141)
    x, z = X[area]+722, Z[area]-5409
    y = heights[area]
    west = x < 0
    station = np.where(west, -x-45, x-75)
    waviness = 3*np.cos(z*.152)+4*np.sin(z*.071)
    mouth = station+waviness-9*ramp(-61,-101,z)
    strength = ramp(-4,19,mouth)*ramp(120,67,station)
    top = 36 + 3.1*np.sin(x*.106+z*.039) + 1.2*np.cos(x*.33-z*.074)
    toe = -53 + 6*np.sin(x*.12) + 11*ramp(22,79,station)
    length = ramp(toe+44,toe-2,z)*ramp(-155,-98,z)
    y += np.maximum(0,top+station*.085-y)*strength*length
    # Seal only the far banks. Width recedes irregularly under the rim.
    d = np.abs(x-11) + 5*np.sin(z*.19) + 3*np.cos(z*.42)
    edge = ramp(77,101,d)*ramp(174,122,d)*ramp(-33,-62,z)*ramp(-162,-111,z)
    y += np.maximum(0,36+3*np.sin(x*.16)-y)*edge
    # The dry, separate seed bank has a 19 by 22 m playable room below
    # the spillway deck. Keep every lattice corner below its floor.
    r = np.hypot(np.maximum(0,abs(x-15)-18),np.maximum(0,abs(z+63)-18))
    y += (9.33-y)*ramp(15,0,r)
    heights[area] = y


def service_yards(heights):
    # Work on small rectangles of the 8 m survey, with a separate shoulder
    # for each slab. The east and west aprons of Fort Hood have different
    # floor levels, as do production and receiving at the Wattz plant.
    # Each row specifies the centre, half extents, grade and transition.
    for x,z,w,d,y,blend in (
        (53,-2297,19,22,-33.65,24),  # Fort Hood motor pool
        (11,-2284,9,11,-30.08,16),  # Fort Hood recon depot
        (672,1914,16,7,-7.62,8),  # Wattz intake
        (672,1890,14,6,-5.9,10),  # Wattz returns
        (663,3685,13,9,-16.88,18),  # Circuit of the Americas pit lane
        (-680,-3559,15,18,1.43,14),  # Nuk-ee's forecourt
        (-286,5729,9,6,-11.18,10),  # Gruene Hall entrance
    ):
        area = (abs(X-x)<w+blend)&(abs(Z-z)<d+blend)
        radius = np.hypot(np.maximum(0,abs(X[area]-x)-w),np.maximum(0,abs(Z[area]-z)-d))
        heights[area] += (y-heights[area])*ramp(blend,0,radius)


def bake(work):
    rng = np.random.default_rng(18360302)
    survey = json.loads((work/'roads.json').read_text())
    original = np.fromfile(work/'survey.f32','<f4').reshape(X.shape)
    # Warp the faults at several independent wavelengths. River fans use a
    # shallower incision than the limestone ledges west of the railway.
    def displace(axis):
        return axis+field(rng,231)*30+field(rng,83)*12+field(rng,34)*4
    x,z = displace(X),displace(Z)
    macro,fold,flutes,grit = [field(rng,p) for p in (450,152,51,19)]
    chalk = ramp(-1050,-2100,X)*ramp(-2200,-3400,Z)
    west = ramp(600,-1570,X)
    height = sandstone(x,z,flutes,grit)
    rock = ramp(3,43,height)
    # Overlapping bedding planes run obliquely across the old rounded hills.
    slope = (x+z*.48)*.0108+macro+fold*.43
    beds = ramp(-.37,.52,np.sin(slope)+flutes*.14)
    land = (1-rock)*((.48+west)*(.54*macro*13+fold*3.7+6.5*(beds-.4)))
    # Cut dendritic washes through softer layers and leave fluted spurs.
    stream = np.abs(np.sin(z*.006+x*.008+macro*.71+fold*.28)+flutes*.044)
    wash = ramp(.39,.01,stream)*(5+west*6)
    wash += ramp(.12,.008,stream)*(4+chalk*5)
    strength = .48+west*.45+chalk*.53
    gully = ramp(.53,.04,abs(fold+.44*flutes+.13*grit))
    delta = height + land - wash*(1-.7*rock) + strength*(flutes*2.1+grit*.75-gully*4.2)
    # Thin resistant beds follow a small regional dip, not a periodic sawtooth.
    y = original+delta+.004*x-.002*z
    levels = y/9.3
    f = levels-np.floor(levels)
    steps = 9.3*(ramp(.27,.59,f)-f)
    delta += steps*(.19+.2*west+.35*rock)
    delta = gaussian_filter(delta,.52)*protection(survey,.8*fold+.2*flutes)
    heights = excavate(survey,original,original+delta,X,Z).astype('<f4')
    canyon_dam(heights)
    service_yards(heights)
    align(heights,X,Z,survey['roads'])
    heights.tofile(WORLD/'beds.bin')
    write_field(WORLD/'catchment.png',heights)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('work',type=Path)
    bake(parser.parse_args().work)
