"""Final small cuts and fills at occupied lots on the 8 m Texas survey.

Keep through routes on their original triangles. Each building gets a slab
and a curved shoulder, leaving the surrounding relief in place.
"""
import numpy as np
from scipy.spatial import cKDTree


def ease(lo, hi, value):
    t = np.clip((value-lo)/(hi-lo), 0, 1)
    return t*t*(3-2*t)


def align(heights, X, Z, roads):
    rail = cKDTree(np.vstack([v for k, v in roads.items() if k.startswith('rail')]))
    roads = cKDTree(np.vstack([v for k, v in roads.items() if not k.startswith('rail')]))

    def patch(x, z, width, depth, blend, level):
        area = (np.abs(X-x) < width+blend) & (np.abs(Z-z) < depth+blend)
        u, v = X[area]-x, Z[area]-z
        shoulder = np.hypot(np.maximum(0,abs(u)-width), np.maximum(0,abs(v)-depth))
        points = np.column_stack((X[area], Z[area]))
        weight = ease(blend, 0, shoulder)
        weight *= ease(12, 19, rail.query(points)[0])
        weight *= ease(19, 30, roads.query(points)[0])
        target = level(u,v) if callable(level) else level
        heights[area] += weight*(target-heights[area])

    # Mart loading slab, apron below the surviving ramp, shelter footings.
    patch(-101,2632,32,37,23,lambda u,v: 19.4 - 1.6*ease(8,29,v))
    patch(-304,2136,20,21,15,9.45)
    # Raised lips around a bomb crater. Keep the sign and hangar on the apron.
    def impact(u,v):
        r = np.hypot(u/51, v/34)+.05*np.sin(u*.35+v*.15)+.025*np.sin(v*.65-u*.28)
        return -19.3-12.5*ease(.98,.18,r)+3.6*ease(1.36,1.,r)*ease(.68,.98,r)
    patch(-2856,-5840,61,37,24,impact)
    patch(-2820,-5766,20,16,19,-16.2)
    # A shallow step between Fort Hood's two parallel flight lines.
    patch(37,-2321,43,31,22,lambda u,v: -30.08-3.57*ease(-2,3,u))
    # Keep the banking and elevation change on both straights. The geometry
    # follows these survey triangles, including the steep west hairpin.
    def circuit(u,v):
        height = -13.9 + .044*u + 1.8*np.sin(u*.034+v*.025)
        turn = np.hypot(u/81,v/49)
        pad = -13.9 + .045*u
        return height + (pad-height)*ease(-32,-61,v) + .82*ease(.92,1.24,turn)
    patch(704,3743,93,69,32,circuit)
    patch(699,3671,53,10,16,lambda u,v: -16.88+1.55*np.clip(np.floor((u+52)/26),0,3))
    # Belton's upstream saddle closes against the two end buttresses.
    def belton(u,v):
        bank = ease(27,46,np.abs(u)+np.sin(.33*v)*2.)*ease(42,0,v)
        bed = ease(17,4,abs(u-2*np.sin(.17*v)))*ease(-1,21,v)
        return -18.8 + bank*11 - 1.58*bed + 3.1*ease(-12,-37,v)
    patch(-403,92,43,37,27,belton)
    patch(-429,114,9,14,9,-18.8)
    # Gruene's porch, stage and public dance floor sit above the rail cut.
    patch(-280,5713,18,22,23,-8.25)
    # The long pump islands drain east to west. The chop shops and the
    # service yard to the west of them have a separate thickened apron.
    patch(-633,-3550,47,51,23,lambda u,v: 3.9 + .041*u)
    patch(-634,-3609,42,15,14,3.85)
    patch(-561,-3548,24,49,19,6.7)
    patch(687,1866,42,25,24,-5.9)
    patch(728,1887,10,10,12,-5.9)
    patch(-1809,-6176,58,52,23,-3.8)
