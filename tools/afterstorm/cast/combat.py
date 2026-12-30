"""Original upper-body and contact animation on the project's biped.

Rifle coordinates are in metres about the centre of the firing grip. The
runtime mount uses the inverse of the right wrist pose below. The other
hand is solved against the same rigid receiver for every key.
"""
import numpy as np
from scipy.spatial.transform import Rotation

from rig import flip

RIGHT_WRIST = np.array([-.036, .0, -.093])
LEFT_WRIST = np.array([.082, -.024, .184])
RIGHT_BASIS = np.array([[0., 0., 1.], [1., 0., 0.], [0., 1., 0.]])
LEFT_BASIS = np.array([[0., -1., 0.], [0., 0., 1.], [-1., 0., 0.]])


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-6)


def axis(which, radians):
    angles = np.asarray(radians)
    return Rotation.from_euler(which, angles.reshape((*angles.shape, 1))).as_matrix()


def smooth(t, a, b):
    x = np.clip((t-a)/(b-a), 0., 1.)
    return x*x*(3-2*x)


class Posture:
    def __init__(self, rig, motion):
        self.rig = rig
        self.t = np.arange(len(motion[0])) / motion[2]
        self.hips, self.local = [np.copy(v) for v in motion[:2]]

    def result(self):
        return self.hips, self.local, 1/self.t[1]

    def bone(self, name):
        return self.rig.bones.index(name)

    def tilt(self, name, which, radians):
        i = self.bone(name)
        self.local[:, i] = self.local[:, i] @ axis(which, radians)

    def place(self, name):
        i = self.bone(name)
        chain = []
        while i > 0:
            chain.append(i)
            i = self.rig.parents[i]
        p, basis = self.hips.copy(), self.local[:, 0].copy()
        for j in chain[::-1]:
            p += basis @ self.rig.origin[j]
            basis = basis @ self.local[:, j]
        return p, basis

    def arm(self, side, hand, pole, facing):
        shoulder, _ = self.place(side+"UpperArm")
        _, parent = self.place(side+"Shoulder")
        upper, lower, palm = [self.bone(side+k) for k in ("UpperArm", "LowerArm", "Hand")]
        a, b = [np.linalg.norm(self.rig.origin[k]) for k in (lower, palm)]
        direction = unit(hand-shoulder)
        span = np.clip(np.linalg.norm(hand-shoulder, axis=1), abs(a-b)+.025, a+b-.003)
        joint = ((a*a-b*b + span*span)/(2*span))[:, None]
        inward = np.cross(direction, pole)
        bend = unit(np.cross(inward, direction))
        elbow = direction*joint + bend*np.sqrt(np.maximum(0, a*a-joint*joint))
        y1, y2 = unit(elbow), unit(direction*span[:, None]-elbow)
        # X is the hinge on both biped arms. An inward elbow angle is negative.
        x = unit(np.cross(y2, y1))
        arm = np.stack((x, y1, np.cross(x, y1)), axis=-1)
        fore = np.stack((x, y2, np.cross(x, y2)), axis=-1)
        self.local[:, upper] = flip(parent) @ arm
        self.local[:, lower] = flip(arm) @ fore
        self.local[:, palm] = flip(fore) @ facing

    def curl(self, side, fold, trigger=False):
        for digit in ["Index", "Middle", "Ring", "Little"]:
            for j, segment in enumerate(["Proximal", "Intermediate", "Distal"]):
                i = self.bone(side + digit + segment)
                angles = (.22, .33, .40) if trigger and digit=="Index" else (.73, 1.42, .97)
                self.local[:, i] = axis("x", angles[j]*fold)

    def brace(self, load, drop=.050, spread=.174):
        # Plant the shoes in a staggered stance. The pelvis can transfer weight
        # between the feet, while each ankle retains its world-space sole angle.
        for side, sign in [("Left", 1), ("Right", -1)]:
            ids = [self.bone(side+k) for k in ("UpperLeg", "LowerLeg", "Foot")]
            upper, lower, sole = ids
            a, b = [np.linalg.norm(self.rig.origin[k]) for k in ids[1:]]
            _, basis = self.place(side+"Foot")
            if side=="Left":
                self.hips[:, 1] -= drop+.018*load
                self.hips[:, 2] += -.023+.053*load
            hip, _ = self.place(side+"UpperLeg")
            # Both shoes stood at this ankle height in the source rest pose.
            target = np.array([sign*spread,.106,sign*.151])
            direction = unit(target-hip)
            span = np.minimum(np.linalg.norm(target-hip,axis=1),a+b-.0015)
            joint = ((a*a-b*b+span*span)/(2*span))[:,None]
            pole = [sign*.32,0,1]
            bend = unit(np.cross(np.cross(direction,pole),direction))
            knee = direction*joint+bend*np.sqrt(np.maximum(0,a*a-joint*joint))
            thigh, calf = unit(knee),unit(direction*span[:,None]-knee)
            x = unit(np.cross(calf,thigh))
            one = np.stack((x,thigh,np.cross(x,thigh)),axis=-1)
            two = np.stack((x,calf,np.cross(x,calf)),axis=-1)
            self.local[:,upper] = flip(self.local[:,0])@one
            self.local[:,lower] = flip(one)@two
            self.local[:,sole] = flip(two)@basis[0]

    def rifle(self, mode):
        t = self.t
        pulse = t*2*np.pi/t[-1]
        load = np.zeros(len(t))
        back = np.zeros(len(t))
        if mode == "attack":
            load = smooth(t, .02, .34)*(1-smooth(t, .78, 1.18))
            back = smooth(t, .4167, .465)*(1-smooth(t, .465, .67))
        if mode == "volley":
            # Leave the rifle shouldered for three rounds. The live sight
            # modifier supplies recoil at each actual discharge.
            load = smooth(t, .02, .32)*(1-smooth(t, 1.06, 1.2))
        if mode in ["aim", "advance"]:
            load[:] = 1
        move = mode in ["carry", "carry_walk"]
        if mode in ["armed", "aim", "attack", "volley"]:
            self.brace(load)
            self.tilt("Spine", "x", .104)
            self.tilt("Head", "x", -.1)
        self.tilt("Chest", "x", .117*load-.105*back)
        self.tilt("RightShoulder", "z", .24*load)
        self.tilt("LeftShoulder", "z", -.14*load)
        self.tilt("Neck", "z", .28*load)
        self.tilt("Neck", "x", .11*load)
        self.tilt("Head", "x", -.208*load)
        chest, _ = self.place("UpperChest")
        left = .62*(1-load)
        down = (.44 if move else .37)*(1-load) - .075*back
        if move:
            down += .05*np.cos(pulse*2)
            left += .065*np.sin(pulse)
        turn = axis("y", left) @ axis("x", down)
        target = chest + np.stack([
            -.133 + .046*load, -.147 + .282*load, .235 + .013*load-.046*back,
        ], axis=-1)
        for side, wrist, basis, sign in [
            ("Right", RIGHT_WRIST, RIGHT_BASIS, -1), ("Left", LEFT_WRIST, LEFT_BASIS, 1),
        ]:
            self.arm(side, target + turn @ wrist, [sign*.55, -1., -.32], turn @ basis)
            self.curl(side, 1., side=="Right")
        return self.result()

    def feral(self, mode):
        t = self.t
        phase = t*2*np.pi/t[-1]
        swing = np.zeros_like(t)
        ready = np.zeros_like(t)
        if mode == "claw":
            ready = smooth(t, .02, .295)*(1-smooth(t, .295, .5))
            swing = smooth(t, .267, .465)*(1-smooth(t, .5, .835))
        if mode != "charge":
            self.brace(swing-ready*.5,drop=.074,spread=.222)
        self.tilt("Spine", "x", .12+.15*swing)
        self.tilt("Chest", "x", .23+.22*swing-.17*ready)
        self.tilt("UpperChest", "y", .06+.35*swing-.6*ready)
        self.tilt("Neck", "x", -.12-.24*swing)
        self.tilt("Head", "z", .14)
        self.tilt("Head", "x", -.15)
        if mode == "feral":
            self.tilt("Head", "z", .075*np.sin(phase*6))
        if mode == "charge":
            # Keep the recorded contralateral drive in the sprint.
            self.tilt("RightUpperArm", "x", -.26)
            self.tilt("LeftLowerArm", "x", -.21)
            self.curl("Right", .42)
            self.curl("Left", .27)
            return self.result()
        for side, sign in [("Right", -1), ("Left", 1)]:
            a = -.6 if sign == 1 else 1.
            self.tilt(side+"UpperArm", "x", -.48 - a*(.65*ready+1.37*swing))
            self.tilt(side+"UpperArm", "z", .12*sign + sign*.83*ready)
            self.tilt(side+"LowerArm", "x", -.33-.60*ready+.59*swing)
            self.tilt(side+"Hand", "x", -.22+.28*swing)
            self.curl(side, .41-.25*swing)
        return self.result()

    def hit(self):
        pull = smooth(self.t, 0, .095)*(1-smooth(self.t, .115, .565))
        self.tilt("Spine", "x", -.17*pull)
        self.tilt("Chest", "y", .34*pull)
        self.tilt("Neck", "x", -.15*pull)
        self.tilt("RightUpperArm", "x", -.46*pull)
        self.hips[:, 2] -= .052*pull
        return self.result()

    def haul(self, mode):
        t = self.t
        pickup = mode=="heave"
        if pickup:
            lift = smooth(t,.023,.348)
            snap = smooth(t,.488,.694)
            grasp = (1.-lift)
        else:
            # At 60 Hz a physics tick reads the preceding rendered pose.
            # Finish the downswing one key before the .624s and .4s hits.
            fast = mode=="smash"
            lift = smooth(t,.014,.239 if fast else .421)
            snap = smooth(t,.252 if fast else .435,.385 if fast else .598)
            grasp = 0.
        recover = 1.-smooth(t,.697,.988)
        load = lift*(1.-snap)
        drive = snap*recover
        bend = grasp*.83+drive*(.54 if pickup else 1.)
        contact = drive if not pickup else 0.
        # Bring the shoulder sockets within reach of the floor while keeping
        # both soles planted. A waist-high strike cannot drive a shock wave.
        self.brace(load,.084+.182*bend-.07*load+.202*contact,.223)
        self.tilt("Spine","x",.17+.48*bend-.19*load+.345*contact)
        self.tilt("Chest","x",.49*bend-.084*load+.166*contact)
        self.tilt("Neck","x",-.185*contact)
        self.tilt("Head","x",-.30*bend-.13*load-.127*contact)
        for side,sign in [("Right",-1.),("Left",1.)]:
            self.tilt(side+"Shoulder","z",sign*(-.72*load+.21*bend))
            reach = .17+.45*bend+.335*drive+.229*load-.371*contact
            if pickup:
                reach += .293*np.sin(lift*np.pi)
            y = 1.003+load*1.115-.61*bend-.286*contact
            hand = np.column_stack([sign*(.327-.103*load+.039*bend-.101*contact),y,reach])
            # The palms face in while grasping, then rotate under the rim.
            forward = unit(np.column_stack([-.138*sign*(1.-load),-.62+1.53*load,
                                             .47+.09*bend]))
            inward = np.column_stack([-sign*(.87-.58*load),.19+.72*load,-.176*load])
            x = unit(np.cross(forward,inward))
            wrist = np.stack((x,forward,np.cross(x,forward)),axis=-1)
            self.arm(side,hand,[sign*.83,-.34,-.82],wrist)
            self.curl(side,.32 if pickup else .86)
        return self.result()
