"""Foot plants, spinal recovery, ear flicks and tell timing for four and six feet."""
from math import pi, tau
import numpy as np
from scipy.spatial.transform import Rotation

from combat import axis, smooth, unit
from rig import flip, quaternions
from motion import reduce_keys

# Nominal travel in m/s, seconds until contact at 1x, duration of the swing,
# seconds per stride. Contact is keyed to the controller's windup and multiplier.
RHYTHM = {
    "stalker":(5.6,14/60,.733,.397),
    "longtooth":(6.5,.154,.814,.415),
    "marauder":(5.2,12*.75/60,.625,.513),
    "tyrant":(4.2,20/60,74/60,.688),
    "skitter":(6.3,14*2.6/60,48*2.6/60,.302),
    "dragoon":(4.4,18*.9/60,.9,.59),
}


def align(a,b):
    u,v = unit(a),unit(b)
    vec = np.column_stack((np.cross(u,v),1.+(u*v).sum(axis=1)))
    return Rotation.from_quat(unit(vec)).as_matrix()


class Step:
    def __init__(self, rig, action):
        self.g = rig
        self.origin = rig.origin/rig.scale
        self.name = action
        self.insect = rig.name in ("dragoon","skitter")
        self.speed, self.hit, span, self.period = RHYTHM[rig.name]
        spans = dict(idle=3.12,run=self.period,stagger=.6,pain1=.86,die=1.23,die2=1.34,draw=.86)
        self.length = spans.get(action,span)
        total = 33 if action=="run" else round(self.length*30)
        self.t = np.linspace(0,self.length,total+1)
        self.u = self.t/self.length
        self.root = np.tile(self.origin[0],(total+1,1))
        self.turn = np.tile(np.eye(3),(total+1,len(rig.bones),1,1))
        self.set_spine()
        self.solve_feet()

    def pose(self, label, pitch=0., yaw=0., roll=0.):
        if label in self.g.bones:
            self.turn[:,self.g.bones.index(label)] = axis("y",yaw) @ axis("x",pitch) @ axis("z",roll)

    def world(self, idx):
        parent = self.g.parents[idx]
        if parent<0:
            return self.root,self.turn[:,idx]
        p,r = self.world(parent)
        return p+r@self.origin[idx],r@self.turn[:,idx]

    def set_spine(self):
        t,u = self.t,self.u
        w = tau*u
        breath = np.sin(w)
        run = float(self.name=="run")
        death = float(self.name.startswith("die"))
        idle = float(self.name=="idle")
        swing = float(self.name in ("attack","attack2"))
        flank = -1. if self.name=="attack2" else 1.
        flinch = float(self.name in ("pain1","stagger"))
        self.collapse = smooth(t,.11,.71)*death
        fall = self.collapse
        self.pull = smooth(t,0,.43*self.hit)*(1.-smooth(t,.47*self.hit,self.hit))*swing
        self.snap = smooth(t,.39*self.hit,self.hit)*(1.-smooth(t,self.hit*1.1,self.length*.8))*swing
        screech = smooth(t,0.,.12)*(1.-smooth(u,.39,.96))*flinch
        leap = .064*np.cos(w*2.-.8)+.025*np.sin(w)
        if self.insect:
            leap *= .34
        self.root[:,1] += (.007*breath*idle+(leap-.058)*run-.075*self.pull-.048*self.snap-.038*screech)
        self.root[:,2] += -.078*self.pull+.127*self.snap-.101*screech
        height = .251 if self.insect else .321 if self.g.name=="tyrant" else .252
        self.root[:,1] += fall*(height-self.origin[0,1])+.042*death*np.exp(-((t-.811)/.061)**2)
        self.root[:,0] -= fall*.151
        self.root[:,2] -= smooth(u,0.,.52)*death*.19
        root_bank = 1.43*fall+.042*np.cos(w-.3)*run+.008*breath*idle
        self.pose("Root", .077*np.sin(w)*run+.082*self.snap-.105*screech+.09*fall,
                  -.036*breath*run+.113*screech,root_bank)
        self.pose("Chest", -.018*breath*idle-.092*np.sin(w-.51)*run-.09*self.pull+.099*self.snap,
                  .045*np.sin(w+.26)*run+.091*self.pull*flank,-.065*fall-.051*screech)
        self.pose("Neck", -.05*np.sin(w+.35)*run-.11*self.pull+.095*self.snap-.232*screech,
                  .028*breath*idle+flank*(.159*self.pull-.086*self.snap)-.36*fall,.045*screech)
        self.pose("Head", .021*np.cos(w*2)*idle-.229*self.pull+.091*self.snap+.175*fall,
                  .125*np.sin(w*2+.61)*idle-.26*screech+.146*self.snap*flank,.09*fall+.085*self.pull)
        self.pose("Jaw", .035+.049*idle*(1+np.sin(2*w))+.068*run+.505*self.pull+.156*self.snap+
                  .296*screech+.109*fall)
        for suffix, sign in [("R",-1.),("L",1.)]:
            twitch = np.maximum(0,np.cos(w*3+sign*.6))**9*idle
            self.pose("Ear"+suffix, -.041-.35*twitch-.59*run-.64*self.pull,
                      .29*twitch*sign,-.18*sign*twitch-.21*sign*fall)
            self.pose("Claw"+suffix,-.33*self.pull+.23*self.snap,.23*sign*self.pull-.32*sign*self.snap)
        draw = smooth(t,.027,.475)*(1.-smooth(t,.519,.834))*float(self.name=="draw")
        for i in range(6):
            whip = .08*np.sin(w+.37*i)+.04*np.cos(2*w+.38*i)
            coil = (.068*self.pull-.045*self.snap)*float(self.insect)
            flight = [1.05,.0,-.49,-.35,-.13,-.06][i]*draw
            flick = .136*np.sin(w-.61*i)
            if self.insect:
                whip *= .37
                flick *= .61
            self.pose("Tail"+str(i),whip*(1-draw)+flight+coil+.06*fall,
                      flick*(1-draw)+.185*fall,-.18*coil)

    def solve_feet(self):
        for upper,lower,past,foot,pole,phase in self.g.legs:
            a,b,c,d = [self.g.bones.index(k) for k in (upper,lower,past,foot)]
            start = self.g.points[d]
            distal = np.tile(start,(len(self.t),1))
            ankle = np.tile(np.eye(3),(len(self.t),1,1))
            last = ankle.copy()
            outside = 1. if start[0]>0 else -1.
            if self.name=="run":
                t = (self.u-phase)%1.
                length = self.period*self.speed/self.g.scale
                plant = min(.45 if self.insect else .38,(.56 if self.insect else .68)/length)
                off = np.clip((t-plant)/(1.-plant),0.,1.)
                lift = np.sin(pi*off)**1.45
                # Heel velocity is opposite body velocity throughout support.
                distal[:,2] += length*(plant*.5-t+smooth(off,0.,1.))
                distal[:,1] += lift*(.162 if self.insect else .203)
                distal[:,0] += outside*.077*lift
                ankle = axis("x",.33*lift*np.cos(off*pi))
                last = axis("x",lift*(.42+.21*np.cos(off*pi)))
            elif self.name.startswith("die"):
                distal[:,0] += self.collapse*(.389 if outside>0 else .42)
                distal[:,1] += self.collapse*(.334 if outside>0 else -.01)
                distal[:,2] += self.collapse*(-.31 if start[2]<0 else .074)
                ankle = axis("z",self.collapse*.904)
                last = axis("z",self.collapse*1.024)
            elif start[2]>0:
                distal[:,2] += self.snap*.107
                distal[:,1] += self.pull*.067
            target = distal-ankle@self.origin[d]
            p,rot = self.world(self.g.parents[a])
            p = p+rot@self.origin[a]
            length1,length2 = map(np.linalg.norm,[self.origin[b],self.origin[c]])
            span = np.clip(np.linalg.norm(target-p,axis=1),abs(length1-length2)+.0001,length1+length2-.0001)
            direction = unit(target-p)
            bend = unit(np.cross(np.cross(direction,pole),direction))
            joint = ((length1**2-length2**2+span**2)/(2*span))[:,None]
            knee = direction*joint+bend*np.sqrt(np.maximum(0,length1**2-joint**2))
            arm = align(self.origin[b],knee)
            fore = align(self.origin[c],direction*span[:,None]-knee)
            self.turn[:,a] = flip(rot)@arm
            self.turn[:,b] = flip(arm)@fore
            self.turn[:,c] = flip(fore)@ankle
            self.turn[:,d] = flip(ankle)@last

    def attach(self, glb):
        tracks, samplers = [], []
        def add(node,channel,data):
            index = np.array(reduce_keys(data,.0012 if channel=="rotation" else .00038))
            values = index[:,1:]
            if channel=="rotation":
                values = unit(values)
            src = glb.attribute(self.t[index[:,0].astype(int)],"SCALAR",bounds=True)
            dst = glb.attribute(values,"VEC4" if channel=="rotation" else "VEC3")
            tracks.append(dict(sampler=len(samplers),target=dict(node=node,path=channel)))
            samplers.append(dict(input=src,output=dst,interpolation="LINEAR"))
        add(1,"translation",self.root*self.g.scale)
        q = quaternions(self.turn)
        for i in range(q.shape[1]):
            add(i+1,"rotation",q[:,i])
        glb.data.setdefault("animations",[]).append(dict(name=self.name,samplers=samplers,channels=tracks))
