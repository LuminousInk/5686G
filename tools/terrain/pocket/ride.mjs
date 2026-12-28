import * as T from 'three'
import {posts,arrivals,gates} from './arrivals.mjs'
import {Tour} from './tour.mjs'
import {clamp,mix} from './land.mjs'

const {sin,cos,atan2,hypot,PI,abs}=Math
const V=()=>new T.Vector3()
const M=()=>new T.Matrix4()
const fade=(speed,dt)=>1-Math.exp(-speed*dt)
const reduce=(x,delta)=>Math.sign(x)*Math.max(0,abs(x)-delta)
const smooth=T.MathUtils.smoothstep
const loads={water:6,cargo:7,ammo:8}
const up=V().set(0,1,0)
const f=V(),left=V(),normal=V(),point=V(),wheel=M(),turn=M(),roll=M()
const view=V(),target=V()

// Sample the same wheelbase on the deck as in the full game, in metres.
// Imported Godot vehicles face +Z with +X on the driver's left.
function seat(out,land,x,z,t,truck=false){
  const dx=sin(t),dz=cos(t)
  const w=truck?1:.85,l=truck?1.75:1.28
  const surface=truck?(x,z)=>land.roadHeight(x,z):(x,z)=>land.ground(x,z)
  const a=surface(x+l*dx,z+l*dz),b=surface(x-l*dx,z-l*dz)
  const c=surface(x+w*dz,z-w*dx),d=surface(x-w*dz,z+w*dx)
  const h=(a+b+c+d)*.25
  f.set(dx,(a-b)/(2*l),dz).normalize()
  left.set(dz,(c-d)/(2*w),-dx).normalize()
  normal.crossVectors(f,left).normalize()
  left.crossVectors(normal,f)
  out.makeBasis(left,normal,f).setPosition(x,h+(truck?.018:.714),z)
  return h
}

function freight(land,manifest){
  const rigs=[]
  for(const [name,speed,margin,lane,length,trips] of manifest){
    const road=land.roads[name]
    if(!road)continue
    const run=length+Math.PI*lane
    for(const [load,initial] of trips){
      rigs.push({road,speed,margin,lane,length,run,tag:loads[load],initial,pose:M()})
    }
  }
  const convoys={6:[],7:[],8:[]}
  return function update(pos,time){
    convoys[6].length=convoys[7].length=convoys[8].length=0
    for(const rig of rigs){
      const {speed,road,initial,run,lane,margin,length,tag,pose}=rig
      const meter=(initial+time*speed)%(2*run),back=meter>=run
      const d=meter%run,leg=Math.min(d,length)
      const q=road.sample(margin+(back?length-leg:leg))
      if((q.x-pos.x)**2+(q.z-pos.z)**2>425**2)continue
      const theta=atan2(q.dx,q.dz)+(back?PI:0)
      const angle=Math.max(0,d-length)/lane
      const x=q.x-lane*cos(theta+angle),z=q.z+lane*sin(theta+angle)
      seat(pose,land,x,z,theta+angle,true)
      convoys[tag].push(pose)
    }
    return convoys
  }
}

export class Ride{
  constructor(land,meta){
    this.land=land
    this.places={...meta.places,...(meta.places.capitol?posts:{})}
    this.entries=Object.entries(this.places)
    this.tour=new Tour(this.places)
    this.camera=new T.PerspectiveCamera(65,16/9,.13,4100)
    this.player={body:M(),wheels:[M(),M(),M(),M()],hide:false}
    this.traffic=freight(land,meta.freight)
    this.position=V()
    this.airMotion=V()
    this.time=this.dust=0
    this.paused=this.muted=this.hood=this.flying=false
    this.sky='auto'
    this.input=[0,0,0,false,false]
    this.reset(meta.start[9],meta.start[11],atan2(meta.start[6],meta.start[8]))
    this.advance(0)
  }

  reset(x,z,theta){
    this.flying=false
    this.position.set(x,0,z)
    this.theta=theta
    this.airMotion.set(0,0,0)
    this.speed=this.steer=this.spin=0
    this.orbit=this.tilt=this.hold=0
    this.arrived=null
    this.snap=true
  }

  landCar(x,z,direction){
    const {road,d}=this.land.closest(x,z,true)
    const q=road.sample(clamp(d,21,road.length-21))
    const theta=atan2(q.dx,q.dz)
    const reverse=(d>70&&cos(theta-direction)<0)||d>road.length-70
    const t=theta+(reverse?PI:0),offset=Math.min(.43*road.half,2.87)
    this.reset(q.x-cos(t)*offset,q.z+sin(t)*offset,t)
  }

  jump(id){
    if(!Object.prototype.hasOwnProperty.call(this.places,id))return
    const place=this.places[id]
    const [,x,z]=place
    if(this.flying){
      const [ex,ey,ez,tx,ty,tz]=arrivals[id]||[x+47,51,z+93,x,4,z]
      const h=this.land.grade(tx,tz)+ty
      const p=this.position
      p.set(ex,this.land.grade(ex,ez)+ey,ez)
      this.theta=atan2(tx-ex,tz-ez)
      this.tilt=atan2(h-p.y,hypot(tx-ex,tz-ez))
      this.airMotion.set(0,0,0)
    }else if(gates[id]){
      const [a,b,c,d]=gates[id]
      this.reset(a,b,atan2(c-a,d-b))
    }else this.landCar(x,z,PI)
    this.arrived={id,x:this.position.x,z:this.position.z}
  }

  handle(state){
    if(!state)return
    const [steer,gas,rise,brake,boost,px,py,cmd]=state
    if(cmd==='pause'){
      this.input=[0,0,0,false,false]
      this.paused=!this.paused
      return
    }
    if(this.paused)return
    this.input=[steer,gas,rise,brake,boost]
    const p=this.position
    if(steer||gas||rise||brake||px||py||cmd==='mode'||cmd==='reset'||cmd?.startsWith('jump:'))this.tour.active=false
    if(cmd?.startsWith('visit:'))this.tour.play(this,cmd.slice(6),true)
    else if(cmd==='tour'||cmd?.startsWith('tour:'))this.tour.play(this,cmd==='tour'?this.area:cmd.slice(5))
    else if(cmd==='mode'&&!this.flying){
      this.flying=true
      p.copy(this.camera.position)
      p.y+=4
      this.theta+=this.orbit
      this.orbit=0
      this.tilt=-.23
      this.speed=0
    }else if(cmd==='mode'&&this.arrived&&gates[this.arrived.id]){
      this.flying=false
      this.jump(this.arrived.id)
    }else if(cmd==='mode'||cmd==='reset'){
      this.landCar(p.x,p.z,this.theta+this.orbit)
    }else if(cmd==='camera'&&!this.flying){
      this.hood=!this.hood
      this.tilt=this.orbit=this.hold=0
      this.snap=true
    }else if(cmd==='sound')this.muted=!this.muted
    else if(cmd?.startsWith('sky:'))this.sky=cmd.slice(4)
    else if(cmd?.startsWith('jump:'))this.jump(cmd.slice(5))
    if(px||py){
      if(this.flying){
        this.theta-=px*.0038
        this.tilt=clamp(this.tilt-py*.0038,-1.53,1.53)
      }else{
        this.orbit-=px*.0038
        this.orbit=atan2(sin(this.orbit),cos(this.orbit))
        this.tilt=clamp(this.tilt-py*.0038,this.hood?-.96:-.83,this.hood?1.28:.32)
        this.hold=1.75
      }
    }
  }

  fly(dt){
    const [side,forward,rise,slow,boost]=this.input,t=this.theta
    const step=slow?6:boost?154:33
    const p=this.position,a=forward*cos(this.tilt)
    f.set(a*sin(t)+side*cos(t),rise+forward*sin(this.tilt),a*cos(t)-side*sin(t))
    f.clampLength(0,1).multiplyScalar(step)
    this.airMotion.lerp(f,fade(f.lengthSq()?11:16,dt))
    p.addScaledVector(this.airMotion,dt)
  }

  drive(dt){
    const [axis,gas,,brake]=this.input
    const p=this.position,near=this.land.closest(p.x,p.z)
    const rough=!near||near.distance>near.road.half+1
    const limit=rough?18:42
    this.steer=mix(this.steer,axis,fade(9,dt))
    this.hold-=dt
    if(this.hold<=0&&abs(this.speed)>.35){
      const decay=fade(3.8,dt)
      this.orbit*=1-decay
      this.tilt*=1-decay
    }
    if(brake)this.speed=reduce(this.speed,19*dt)
    else{
      const braking=this.speed*gas<0
      this.speed+=gas*(braking?14:gas>0?9.85:5.95)*dt
      this.speed=reduce(this.speed,(.82+(rough?1.48:.34)+.0036*this.speed**2)*dt)
      if(this.speed>limit)this.speed=mix(this.speed,limit,fade(3,dt))
      this.speed=clamp(this.speed,-10,43)
    }
    const speed=this.speed
    const angle=this.steer*(.54/(1+.115*abs(speed)))
    this.rack=angle
    this.theta+=dt*speed*Math.tan(angle)/2.56
    p.x+=speed*sin(this.theta)*dt
    p.z+=speed*cos(this.theta)*dt
    this.spin=(this.spin+dt*speed/.43)%(2*PI)
    this.rough=rough
  }

  frame(dt){
    const p=this.position,t=this.theta,camera=this.camera
    const {body,wheels}=this.player
    const height=this.land.grade(p.x,p.z)
    let pitch=this.tilt
    const a=t+this.orbit
    if(this.flying){
      p.y=clamp(p.y,height+1.35,850)
      camera.position.copy(p)
      this.value=p.y-height
    }else{
      p.y=seat(body,this.land,p.x,p.z,t)
      roll.makeRotationX(this.spin)
      turn.makeRotationY(this.rack||0)
      for(let i=0;i<4;i++){
        const transform=wheels[i],front=i%2
        wheel.makeTranslation(i<2?-.85:.85,-.282,front?1.28:-1.28)
        transform.multiplyMatrices(body,wheel)
        point.setFromMatrixPosition(transform)
        const contact=this.land.ground(point.x,point.z)+.431
        point.y+=clamp(contact-point.y,-.19,.19)
        transform.setPosition(point)
        if(front)transform.multiply(turn)
        transform.multiply(roll)
      }
      const y=body.elements[9]
      this.slope=this.snap?y:mix(this.slope,y,fade(7.2,dt))
      if(this.hood){
        point.set(.29,1.29,.93).applyMatrix4(body)
        camera.position.copy(point)
        pitch+=-.048+this.slope*cos(this.orbit)
      }else{
        const arm=7.74+.034*abs(this.speed)
        const dip=clamp(.323-this.tilt-this.slope*.74,.04,1.27)
        const horizontal=arm*cos(dip)
        point.set(p.x-horizontal*sin(a),0,p.z-horizontal*cos(a))
        const want=p.y+1.58+arm*sin(dip)
        const floor=this.land.ground(point.x,point.z)+.85
        point.y=Math.max(floor,this.snap?want:mix(camera.position.y,want,fade(15,dt)))
        camera.position.copy(point)
        pitch+=atan2(p.y+1.18-point.y,20.6)+this.slope*.73*cos(this.orbit)
      }
      this.value=abs(this.speed)*2.23694
    }
    const fov=this.tour.active?this.tour.fov:this.flying?
      (this.snap?68:mix(camera.fov,68,fade(5,dt))):this.hood?71:63+Math.min(7,abs(this.speed)*.19)
    if(abs(camera.fov-fov)>.02){
      camera.fov=fov
      camera.updateProjectionMatrix()
    }
    view.set(sin(a)*cos(pitch),sin(pitch),cos(a)*cos(pitch))
    target.copy(camera.position).add(view)
    camera.up.copy(up)
    camera.lookAt(target)
    this.bearing=180-a*180/PI
    this.player.hide=this.flying
    this.player.convoys=this.traffic(camera.position,this.time)
    this.snap=false
  }

  advance(dt,state){
    this.handle(state)
    if(this.paused)return
    dt=clamp(dt,0,.16)
    const p=this.position
    const count=Math.max(1,Math.ceil(dt*60))
    for(let i=0;i<count;i++){
      if(this.tour.active)this.tour.advance(this,dt/count)
      else if(this.flying)this.fly(dt/count)
      else this.drive(dt/count)
      const x=clamp(p.x,-3510,1625),z=clamp(p.z,-6960,7860)
      if(!this.flying&&(p.x!==x||p.z!==z))this.speed=0
      p.x=x
      p.z=z
    }
    this.time+=dt
    const phase=this.time%420
    let storm=smooth(phase,380,392)*(1-smooth(phase,408,420))
    const chalk=p.x<=-1500&&p.z<=-3000&&p.z>=-6100
    if(!chalk&&(p.z<-5200+1850*T.MathUtils.pingpong(this.time/150,1)||
      (p.x>800&&p.z>4600)||(p.x<100&&p.x>-1100&&p.z>4900&&p.z<6300)))storm=0
    if(this.sky!=='auto')storm=this.sky==='dust'?1:0
    this.dust=mix(this.dust,storm,fade(1.48,dt))
    let nearest=Infinity
    for(const [id,[,x,z]] of this.entries){
      const distance=(x-p.x)**2+(z-p.z)**2
      if(distance<nearest){nearest=distance;this.area=id}
    }
    if(this.arrived){
      const {id,x,z}=this.arrived
      if(hypot(x-p.x,z-p.z)<33)this.area=id
      else this.arrived=null
    }
    this.frame(dt)
  }

  controls(bridge){
    const {x,z}=this.position
    const raw=bridge(this.flying,x,z,this.value,this.bearing,this.area,true,this.hood,this.paused,this.tour.active)
    return raw?JSON.parse(raw):null
  }
}
