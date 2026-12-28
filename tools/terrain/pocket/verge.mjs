import * as T from 'three'
import {common} from './shaders.mjs'

const tau=Math.PI*2
const seed=(a,b)=>{
  let k=(Math.imul(a,73856093)^Math.imul(b,83120213))>>>0
  return ()=>{
    k=(k+0x6D2B79F5)|0
    let t=Math.imul(k^(k>>>15),1|k)
    t=t+Math.imul(t^(t>>>7),61|t)^t
    return ((t^(t>>>14))>>>0)/4294967296
  }
}
const vertex=`
varying vec3 wp;
varying vec3 albedo;
attribute vec3 paint;
uniform float time;
void main(){
  vec3 at=instanceMatrix[3].xyz;
  float h=distance(cameraPosition,at);
  float scale=1.-smoothstep(74.,120.,h);
  vec3 local=position*scale;
  vec3 wind=vec3(.054,.0,.016)*max(0.,local.y)*sin(at.x*.74+at.z*.13+time*2.1);
  wp=at+mat3(instanceMatrix)*local+wind;
  albedo=paint*(.82+.25*fract(at.x*.17+at.z*.081));
  gl_Position=projectionMatrix*viewMatrix*vec4(wp,1.);
}`
const fragment=common+`
varying vec3 albedo;
void main(){
  vec3 n=normalize(cross(dFdx(wp),dFdy(wp)));
  n=normalize(n+vec3(0.,1.26,0.));
  vec3 lit=light(albedo,n,shadow(wp,.00095),.94);
  gl_FragColor=finish(atmosphere(lit,wp));
}`
function geometry(kind){
  const pos=[],color=[]
  const random=seed(117,kind+7)
  function put(x,y,z,palette,value){
    pos.push(x,y,z)
    color.push(palette[0]*value,palette[1]*value,palette[2]*value)
  }
  if(kind===0||kind===1){
    const straw=kind===0
    const palette=straw?[.725,.556,.326]:[.439,.42,.208]
    const n=straw?19:14
    for(let i=0;i<n;i++){
      const a=i*2.4,dx=Math.sin(a),dz=Math.cos(a)
      const r=random()**.63,h=(1-r*.74)*(.62+.49*random()),w=straw?.026:.057
      const radius=(straw?.34:.69)*r
      const start=straw?radius*.61:.012
      const v=.69+random()*.45
      const point=(offset,depth,z,f)=>put(dx*depth+dz*offset,z,dz*depth-dx*offset,palette,v*f)
      point(-w,start,-.061,.33)
      point(w,start,-.061,.41)
      point(-w*.77,radius*.75,h*.65,.93)
      point(w,start,-.061,.36)
      point(w*.71,radius*.75,h*.65,1)
      point(-w*.77,radius*.75,h*.65,.72)
      point(-w*.77,radius*.75,h*.65,.84)
      point(w*.71,radius*.75,h*.65,1)
      point(0,radius+.09,h,1.36)
    }
  }else{
    const rock=[.527,.383,.271]
    const n=5
    const sides=Array.from({length:n},(_,i)=>{
      const a=tau*i/n,r=.43+random()*.22
      return [r*Math.cos(a),-.098,.82*r*Math.sin(a)]
    })
    const cap=sides.map(([x,,z])=>[x*.656+.054,.197+random()*.175,z*.675])
    for(let i=0;i<n;i++){
      const j=(i+1)%n
      for(const p of [sides[i],sides[j],cap[i],sides[j],cap[j],cap[i],
        cap[i],cap[j],[.054,.431,-.061]])put(...p,rock,p[1]<0?.51:1.16)
    }
  }
  const geo=new T.BufferGeometry()
  geo.setAttribute('position',new T.Float32BufferAttribute(pos,3))
  geo.setAttribute('paint',new T.Float32BufferAttribute(color,3))
  return geo
}

// Generate stable bands of clumped grass, agave and spalls only at the
// observer. The driver's first and second trip see exactly the same banks.
export function verge({land,scene,material}){
  const mat=material(vertex,fragment,{side:T.DoubleSide})
  const meshes=[0,1,2].map(i=>{
    const mesh=new T.InstancedMesh(geometry(i),mat,4200)
    mesh.instanceMatrix.setUsage(T.DynamicDrawUsage)
    mesh.count=0
    mesh.frustumCulled=false
    scene.add(mesh)
    return mesh
  })
  const cells=new Map(),side=32
  const v=new T.Vector3()
  function scatter(ix,iz){
    const rng=seed(ix,iz)
    const items=[]
    const x0=ix*side,z0=iz*side
    const lush=z0>4700&&z0<6200
    const city=(z0<-5250||Math.abs(z0-3330)<770||Math.abs(z0+1980)<500||z0>6930)
    const count=5+Math.floor(rng()*(lush?19:city?9:14))
    for(let n=0;n<count;n++){
      const cx=x0+rng()*side,cz=z0+rng()*side
      if(Math.abs(cx)<152&&Math.abs(cz)<145)continue
      const near=land.closest(cx,cz)
      const edge=near?near.distance-near.road.half:100
      if(edge<.34)continue
      if(city&&edge>8&&rng()<.56)continue
      const h=land.grade(cx,cz)
      if(land.rivers.some(([a,b,c])=>Math.abs(cx-a)<255&&Math.abs(cz-b)<62&&h<c-4.2))continue
      const slope=Math.abs(land.grade(cx+2,cz)-h)+Math.abs(land.grade(cx,cz+2)-h)
      const gravel=rng()<.38||slope>1.62||edge<2
      const count=2+Math.floor(4*rng())
      for(let j=0;j<count;j++){
        const distance=j===0?0:rng()*Math.min(edge-.27,2.23)
        const dir=tau*rng()
        const x=cx+Math.cos(dir)*distance,z=cz+Math.sin(dir)*distance
        // Leave the 48-gate race surface clear, including the inner kerb.
        if(Math.abs(x-704)<94&&Math.abs(z-3743)<60){
          const u=(x-704)/81,v=(z-3743)/49,r=Math.hypot(u,v)
          if(Math.abs(r-1)*r < 7.4*Math.hypot(u/81,v/49))continue
        }
        const rock=gravel||rng()<.29
        const kind=rock?2:j===0&&rng()<.38?1:0
        let scale=rock?.085+.424*rng():.18+.411*rng()
        if(j===0)scale*=rock?1.79:1.62
        if(city&&!rock)scale*=.74
        const height=land.grade(x,z)-scale*(rock?.021:.066)
        const m=new T.Matrix4().makeRotationY(tau*rng())
        m.scale(v.set(scale,scale*(.63+.57*rng()),scale))
        m.setPosition(x,height,z)
        items.push({kind,m})
      }
    }
    return {ix,iz,items}
  }
  let lastX=NaN,lastZ=NaN
  return camera=>{
    const {x,y,z}=camera.position
    const visible=y-land.grade(x,z)<121
    for(const mesh of meshes)mesh.visible=visible
    if(!visible)return
    const a=Math.floor(x/side),b=Math.floor(z/side)
    if(lastX===a&&lastZ===b)return
    lastX=a;lastZ=b
    for(const mesh of meshes)mesh.count=0
    for(const [key,cell] of cells){
      if(Math.max(Math.abs(cell.ix-a),Math.abs(cell.iz-b))>4)cells.delete(key)
    }
    for(let i=a-4;i<=a+4;i++){
      for(let j=b-4;j<=b+4;j++){
        const key=i*2048+j
        if(!cells.has(key))cells.set(key,scatter(i,j))
        for(const {kind,m} of cells.get(key).items){
          const mesh=meshes[kind]
          if(mesh.count<mesh.instanceMatrix.count)mesh.setMatrixAt(mesh.count++,m)
        }
      }
    }
    for(const mesh of meshes)mesh.instanceMatrix.needsUpdate=true
  }
}
