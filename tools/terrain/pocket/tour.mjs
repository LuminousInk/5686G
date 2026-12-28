import shots from '../../../src/ui/location_shots.json' with {type:'json'}

import visits from '../../../src/ui/pilgrimage.json' with {type:'json'}

// Same four-second quadratic dolly and aim curves as the 720p reference clips.
// Prep the end frame before yielding control to the player at the final stop.
function sample(rows,start,i,t){
  const u=1-t
  return rows[start][i]*u*u+2*rows[start+1][i]*u*t+rows[start+2][i]*t*t
}
const hold=.6, duration=4

export class Tour{
  constructor(places){
    this.order=Object.keys(shots).filter(id=>Object.hasOwn(places,id))
    this.active=false
  }

  play(view,id,local=false){
    if((this.active&&!local)||!this.order.length){
      this.active=false
      return
    }
    this.active=true
    const stay=local&&this.order.includes(id)
    this.sequence=stay?[...Object.keys(visits).filter(k=>visits[k].stop===id),id]:this.order
    this.index=stay?0:Math.max(0,this.order.indexOf(id))
    this.left=this.sequence.length
    view.flying=true
    view.speed=view.orbit=view.hold=0
    view.airMotion.set(0,0,0)
    this.elapsed=-hold
    this.frame(view)
  }

  advance(view,dt){
    this.elapsed+=dt
    if(this.elapsed>=duration+hold){
      if(--this.left===0){
        this.active=false
        return
      }
      this.index=(this.index+1)%this.sequence.length
      this.elapsed=-hold
    }
    this.frame(view)
  }

  frame(view){
    const key=this.sequence[this.index]
    const shot=shots[key]||visits[key],id=shot.stop||key
    const {marks:m,fov}=shot
    const t=Math.max(0,Math.min(1,this.elapsed/duration))
    const p=view.position
    p.set(sample(m,0,0,t),sample(m,0,1,t),sample(m,0,2,t))
    const dx=sample(m,3,0,t)-p.x,dy=sample(m,3,1,t)-p.y,dz=sample(m,3,2,t)-p.z
    view.theta=Math.atan2(dx,dz)
    view.tilt=Math.atan2(dy,Math.hypot(dx,dz))
    view.arrived={id,x:p.x,z:p.z}
    this.fov=fov
  }
}
