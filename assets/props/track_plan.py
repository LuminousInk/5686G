"""Curve sampling shared by Blender and the standalone yard validator."""

CAR_SPACING = 6.65


def path(controls):
    # Connected cubic Beziers. Keep each joint as a sample so the leads meet the main exactly.
    pts = [controls[0]]
    for i in range(0,len(controls)-1,3):
        a,b,c,d = controls[i:i+4]
        for j in range(1,33):
            t = j/32
            u = 1-t
            pts.append(a*u**3 + b*(3*u*u*t) + c*(3*u*t*t) + d*t**3)
    return pts
