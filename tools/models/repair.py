"""Refit two FBX-derived skin bindings in the staging directory only."""
import numpy as np
from geometry import array, bind, hierarchy, points, write


def update(doc, blob, attr, selection, linear, shift):
    xyz = array(doc, blob, attr['POSITION'])
    xyz[selection] = xyz[selection] @ linear.T + shift
    acc = doc['accessors'][attr['POSITION']]
    acc['min'] = xyz.min(0).tolist()
    acc['max'] = xyz.max(0).tolist()
    for key in ('NORMAL', 'TANGENT'):
        if key not in attr:
            continue
        vectors = array(doc, blob, attr[key])
        matrix = np.linalg.inv(linear) if key == 'NORMAL' else linear.T
        v = vectors[selection, :3] @ matrix
        vectors[selection, :3] = v / np.maximum(np.linalg.norm(v, axis=1)[:, None], 1e-9)


def windmill(doc, blob):
    """Match the scale of the gear housing and rudder to the rotating head.
    The wheel, mast, ladders, materials and original moving joints are retained.
    """
    skin = doc['skins'][0]
    joint = next(i for i, n in enumerate(skin['joints'])
                 if doc['nodes'][n]['name'].startswith('VerticalRotation_'))
    unbind = np.linalg.inv(bind(doc, blob, skin)[joint])
    count = 0
    for mesh in doc['meshes']:
        name = mesh['name']
        if not name.startswith(('Gearbox_', 'Wing_', 'WingPylon_')):
            continue
        # The original tail is modelled in a vertical XY plane in a separate
        # exporter unit system. Its axle meets the rotor at y=2.21226 m.
        axes = np.diag([.021, .021, .021])
        if name.startswith('Gearbox_'):
            axes[2, 2] = .18
        offset = np.array([0., 2.21226, 0.]) - axes @ [.48, 660.41, 0.]
        for prim in mesh['primitives']:
            attr = prim['attributes']
            update(doc, blob, attr, slice(None), unbind[:3, :3] @ axes,
                   unbind[:3, :3] @ offset + unbind[:3, 3])
            joint_ids = array(doc, blob, attr['JOINTS_0'])
            joint_ids[:] = joint
            count += 1
    if count != 3:
        raise ValueError('Unexpected windmill mesh layout')


def eyes(doc, blob):
    """Bind each eye mesh around its original eye control in model space."""
    world = hierarchy(doc)
    skin = doc['skins'][0]
    inv = bind(doc, blob, skin)
    found = False
    for mesh in doc['meshes']:
        if mesh.get('name') != '0eyes_Head_0':
            continue
        attr = mesh['primitives'][0]['attributes']
        xyz = array(doc, blob, attr['POSITION'])
        joints = array(doc, blob, attr['JOINTS_0'])[:, 0]
        for j in np.unique(joints):
            which = joints == j
            p = xyz[which]
            middle = (p.max(0) + p.min(0)) * .5
            joint = world[skin['joints'][j]]
            transform = np.linalg.inv(joint @ inv[j])
            scale = .052 / np.max(p.max(0)-p.min(0))
            matrix = transform[:3, :3] * scale
            origin = transform[:3, :3] @ joint[:3, 3] + transform[:3, 3]
            update(doc, blob, attr, which, matrix, origin - matrix @ middle)
            found = True
    if not found:
        raise ValueError('Unexpected eye mesh layout')


def repair(slot, path, doc, blob):
    if slot not in (25, 57):
        return False
    # Detect the detached pieces from the posed vertices, so a second cook
    # or a corrected source can never compound an existing adjustment.
    outside = any(np.max(np.abs(vertices)) > 100 for _, vertices in points(doc, blob))
    if not outside:
        return False
    (eyes if slot == 25 else windmill)(doc, blob)
    write(path, doc, blob)
    return True
