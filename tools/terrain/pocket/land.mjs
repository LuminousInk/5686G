export const clamp=(value,low,high)=>Math.max(low,Math.min(high,value))
export const mix=(a,b,t)=>a+(b-a)*t
const smooth=(a,b,d)=>{
  const t=clamp((d-a)/(b-a),0,1)
  return t*t*(3-2*t)
}
export const at=(a,v,key)=>mix(a[v.i][key],a[v.i+1][key],v.t)

export function unpack(data){
  const n=new DataView(data.buffer,data.byteOffset,data.byteLength).getUint32(0,true)
  const header=JSON.parse(new TextDecoder().decode(data.subarray(4,4+n)))
  const f=data.subarray(4+n),{width,height}=header
  const size=width*height
  if(f.length!==2*size||size!==705*1921)throw Error('Terrain download was incomplete.')
  const heights=new Float32Array(size)
  for(let j=0,i=0;j<height;j++)for(let k=0;k<width;k++,i++){
    const d=f[i]+256*f[i+size]
    heights[i]=((d>>>1)^-(d&1))/32+(k?heights[i-1]:0)+(j?heights[i-width]:0)-(j&&k?heights[i-width-1]:0)
  }
  return new Land(header,heights)
}

class Route{
  constructor(name,deltas){
    this.name=name
    this.rail=name.startsWith('rail')
    this.circuit=name==='cota'
    this.half=this.circuit?6.62:this.rail?2.1:name==='i35'?8:5
    this.paved=!this.rail&&name!=='access'
    this.path=[]
    this.length=0
    let x=0,z=0
    for(let i=0;i<deltas.length;i+=2){
      const a=deltas[i]/32,b=deltas[i+1]/32
      if(i&&a===0&&b===0)continue
      if(i)this.length+=Math.hypot(a,b)
      this.path.push({x:x+=a,z:z+=b,d:this.length})
    }
    for(let i=0;i<this.path.length;i++){
      const v=this.path[i],last=this.path.length-1
      const a=this.path[i?i-1:this.circuit?last-1:0]
      const b=this.path[i<last?i+1:this.circuit?1:last]
      const inv=1/Math.max(.001,Math.hypot(b.x-a.x,b.z-a.z))
      v.dx=(b.x-a.x)*inv
      v.dz=(b.z-a.z)*inv
    }
  }
  sample(meter){
    const d=clamp(meter,0,this.length),p=this.path
    let lo=0,hi=p.length-1
    while(hi>lo+1){
      const j=lo+hi>>>1
      if(p[j].d>d)hi=j
      else lo=j
    }
    const t=(d-p[lo].d)/(p[hi].d-p[lo].d)
    const s={t,i:lo}
    return {x:at(p,s,'x'),z:at(p,s,'z'),dx:at(p,s,'dx'),dz:at(p,s,'dz'),d}
  }
}
class Land{
  constructor(head,heights){
    Object.assign(this,head,{heights})
    this.legs=[]
    this.tiles=new Map()
    this.roads={}
    for(const [id,raw] of this.routes){
      const road=this.roads[id]=new Route(id,raw)
      const p=road.path
      for(let i=0;i<p.length-1;i++){
        const a=p[i],b=p[i+1]
        if(!road.paved)continue
        const leg={a,b,road,vx:b.x-a.x,vz:b.z-a.z,len:b.d-a.d}
        if(!road.circuit)this.legs.push(leg) // Highway recovery skips the track.
        const key=this.cell((a.x+b.x)/2,(a.z+b.z)/2)
        if(!this.tiles.has(key))this.tiles.set(key,[])
        this.tiles.get(key).push(leg)
      }
    }
    this.routes=null
  }
  cell(x,z){return Math.floor(x/64)+1024*Math.floor(z/64)}
  closest(x,z,any=false){
    let best=any?Infinity:1024,bestLeg=null,t=0
    const inspect=leg=>{
      const ax=x-leg.a.x,az=z-leg.a.z
      const v=clamp((ax*leg.vx+az*leg.vz)/(leg.len*leg.len),0,1)
      const dx=ax-v*leg.vx,dz=az-v*leg.vz,r2=dx*dx+dz*dz
      if(r2<best){best=r2;bestLeg=leg;t=v}
    }
    if(any){for(const leg of this.legs)inspect(leg)}
    else{
      const id=this.cell(x,z)
      for(let i=-1;i<=1;i++)for(let j=-1;j<=1;j++){
        const bin=this.tiles.get(id+i*1024+j)
        if(bin)for(const leg of bin)inspect(leg)
      }
    }
    if(!bestLeg)return null
    const {road,a,len}=bestLeg,d=a.d+len*t
    return {...road.sample(d),road,distance:Math.sqrt(best)}
  }
  // The game divides every 8 m square into these two triangles, including at
  // road edges. Physics, tyres, terrain mesh and grounding use the same split.
  grade(x,z){
    const u=clamp((x-this.x0)/8,0,this.width-1.00001)
    const v=clamp((z-this.z0)/8,0,this.height-1.00001)
    const i=Math.floor(u),j=Math.floor(v),a=u-i,b=v-j
    const f=this.heights,w=this.width,h=j*w+i
    return a+b<=1?f[h]*(1-a-b)+f[h+1]*a+f[h+w]*b:
      f[h+w+1]*(a+b-1)+f[h+1]*(1-b)+f[h+w]*(1-a)
  }
  deck(x,z){
    const h=this.grade(x,z)
    for(const [rx,rz,level] of this.rivers){
      const dx=x-rx,d=Math.abs(dx)
      if(d>440||Math.abs(z-rz)>175)continue
      const branch=(Math.sin(dx*.014)*42+Math.sin(dx*.039)*7)*smooth(42,160,d)
      const dz=Math.abs(z-rz-branch)
      if(dz<115)return Math.max(h,mix(level,h,Math.max(smooth(71,115,dz),smooth(315,440,d))))
    }
    return h
  }
  roadHeight(x,z){return this.deck(x,z)+.18*smooth(90,116,Math.max(Math.abs(x),Math.abs(z)))}
  ground(x,z,near=this.closest(x,z)){
    if(!near||near.distance>near.road.half+2)return this.grade(x,z)
    const height=this.grade(x,z)
    if(near.road.circuit)return height+.113*(1-smooth(6.28,6.72,near.distance))
    return mix(this.roadHeight(x,z)+.035,height,smooth(near.road.half-.15,near.road.half+2,near.distance))
  }
}
