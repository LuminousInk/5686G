import * as T from 'three'
import * as program from './shaders.mjs'
import {clamp} from './land.mjs'

function read(bytes){
  const n=new DataView(bytes.buffer,bytes.byteOffset,4).getUint32(0,true)
  const meta=JSON.parse(new TextDecoder().decode(bytes.subarray(4,n+4)))
  let pos=4+n
  function take(Type,count){
    const end=pos+count*Type.BYTES_PER_ELEMENT
    if(end>bytes.length)throw Error('Incomplete district data.')
    const offset=bytes.byteOffset+pos
    const result=offset%Type.BYTES_PER_ELEMENT===0?new Type(bytes.buffer,offset,count):
      new Type(bytes.buffer.slice(offset,offset+end-pos))
    pos=end
    return result
  }
  const models=[]
  for(const [offset,v,ni,count,style,texture,painted,uv] of meta.models){
    if(pos!==offset+4+n)throw Error('Unrecognized district data.')
    const vertex=take(Int16Array,v*3)
    const coords=texture>=0?take(Uint16Array,v*2):new Uint16Array(v*2)
    const paint=painted?take(Uint8Array,v*3):new Uint8Array(v*3).fill(255)
    const index=take(Uint16Array,ni)
    const basis=take(Uint16Array,count*9)
    const origin=take(Float32Array,count*3)
    const tint=take(Uint8Array,count*3)
    const tag=take(Uint8Array,count)
    const end=take(Uint8Array,count)
    const window=new T.Vector4(...(uv||[0,0,1,1]))
    const slot=meta.atlas[texture]
    const tile=slot?new T.Vector4(slot[0]/2048,slot[1]/2048,slot[2]/2048,0):new T.Vector4(0,0,0,0)
    models.push({vertex,coords,paint,index,basis,origin,tint,tag,end,style,window,tile,count,ni})
  }
  return {models,meta}
}

function signboards(base,decals){
  const verts=[],coord=[],ink=[],index=[]
  const center=new T.Vector3(),right=new T.Vector3(),up=new T.Vector3(),point=new T.Vector3()
  for(const [rect,,pose,size,color] of decals){
    const [x,y,w,h,span]=rect
    center.fromArray(pose,9)
    right.fromArray(pose).multiplyScalar(.5*size*span)
    up.fromArray(pose,3).multiplyScalar(.5*size*span*h/w)
    const i=verts.length/3
    for(let j=0;j<4;j++){
      const u=j%2,v=j>>1
      point.copy(center).addScaledVector(right,2*u-1).addScaledVector(up,1-2*v)
      verts.push(point.x,point.y,point.z)
      coord.push((x+w*u)/2048,(y+h*v)/2048)
      ink.push(...color)
    }
    index.push(i,i+2,i+1,i+1,i+2,i+3)
  }
  const g=new T.BufferGeometry()
  g.setIndex(index)
  g.setAttribute('position',new T.Float32BufferAttribute(verts,3))
  g.setAttribute('uv',new T.Float32BufferAttribute(coord,2))
  g.setAttribute('ink',new T.Float32BufferAttribute(ink,3))
  const mesh=new T.Mesh(g,base.material(program.signVertex,program.signFragment,{
    side:T.DoubleSide,polygonOffset:true,polygonOffsetFactor:-1,polygonOffsetUnits:-2
  }))
  base.scene.add(mesh)
}

function shadowPass(base,renderer,size){
  const camera=new T.OrthographicCamera(-48,48,48,-48,2,287)
  camera.layers.set(1)
  const map=new T.WebGLRenderTarget(size,size,{depthBuffer:true})
  map.depthTexture=new T.DepthTexture(size,size,T.UnsignedIntType)
  map.depthTexture.minFilter=T.NearestFilter
  map.depthTexture.magFilter=T.NearestFilter
  const depthMat=new T.MeshDepthMaterial({side:T.DoubleSide,colorWrite:false})
  const center=new T.Vector3(),toward=new T.Vector3()
  base.uni.shadowTex.value=map.depthTexture
  function render(view,height){
    if(height>105){
      base.uni.hasShadow.value=0
      return
    }
    view.getWorldDirection(toward)
    center.copy(view.position).addScaledVector(toward,23)
    center.y-=Math.max(2,height*.4)
    const units=size/96
    center.multiplyScalar(units).round().multiplyScalar(1/units)
    camera.position.copy(center).addScaledVector(base.uni.sun.value,181)
    camera.lookAt(center)
    camera.updateMatrixWorld()
    base.uni.sunMatrix.value.multiplyMatrices(camera.projectionMatrix,camera.matrixWorldInverse)
    base.uni.hasShadow.value=1
    base.scene.overrideMaterial=depthMat
    renderer.setRenderTarget(map)
    renderer.render(base.scene,camera)
    renderer.setRenderTarget(null)
    base.scene.overrideMaterial=null
  }
  return {render,dispose(){map.dispose();depthMat.dispose()}}
}

const unit=new T.Matrix4(),tmp=new T.Matrix4(),sphere=new T.Sphere()
function send(group,mat,source){
  const index=group.mesh.count++
  group.mesh.setMatrixAt(index,mat)
  const color=group.tint,offset=index*3
  group.colors[offset]=color[source]
  group.colors[offset+1]=color[source+1]
  group.colors[offset+2]=color[source+2]
}

function prepare(group,base,material){
  const {vertex,index,paint,coords,window,style,tile,count}=group
  const g=new T.BufferGeometry()
  g.setAttribute('position',new T.BufferAttribute(vertex,3,true))
  g.setAttribute('ink',new T.BufferAttribute(paint,3,true))
  g.setAttribute('uv',new T.BufferAttribute(coords,2,true))
  g.setIndex(new T.BufferAttribute(index,1))
  const limit=count+32
  group.colors=new Uint8Array(3*limit)
  group.colorAttr=new T.InstancedBufferAttribute(group.colors,3,true).setUsage(T.DynamicDrawUsage)
  g.setAttribute('tint',group.colorAttr)
  const mesh=group.mesh=new T.InstancedMesh(g,material,limit)
  mesh.frustumCulled=false
  mesh.instanceMatrix.setUsage(T.DynamicDrawUsage)
  mesh.layers.enable(1)
  mesh.count=0
  mesh.onBeforeRender=(renderer,scene,camera,geo,mat)=>{
    if(mat!==material)return
    base.uni.uvWindow.value=window
    base.uni.swatch.value=tile
    base.uni.look.value=style
    mat.uniformsNeedUpdate=true
  }
  base.scene.add(mesh)
}

function flush(group){
  const mesh=group.mesh
  mesh.visible=mesh.count>0
  if(!mesh.visible)return
  const matrix=mesh.instanceMatrix,tint=group.colorAttr
  matrix.clearUpdateRanges()
  matrix.addUpdateRange(0,mesh.count*16)
  matrix.needsUpdate=true
  tint.clearUpdateRanges()
  tint.addUpdateRange(0,mesh.count*3)
  tint.needsUpdate=true
}

export function populate(base,data,renderer,{shadowSize=1024}={}){
  const {meta,models}=read(data)
  const f16=Float32Array.from({length:65536},(_,i)=>T.DataUtils.fromHalfFloat(i))
  const tiles=new Map(),dynamic=[],cellSize=128
  base.uni.uvWindow={value:new T.Vector4(0,0,1,1)}
  base.uni.swatch={value:new T.Vector4()}
  base.uni.look={value:0}
  const material=base.material(program.objectVertex,program.objectFragment,{side:T.DoubleSide})
  const shadows=shadowSize?shadowPass(base,renderer,shadowSize):null
  const clusters=[]
  function binAt(x,z){
    const tx=Math.floor(x/cellSize),tz=Math.floor(z/cellSize)
    const id=tz*4096+tx
    let bucket=tiles.get(id)
    if(!bucket){
      bucket={x:(tx+.5)*cellSize,z:(tz+.5)*cellSize,ids:[],range:0,bounds:new T.Box3()}
      tiles.set(id,bucket)
      clusters.push(bucket)
    }
    return bucket
  }
  const local=new T.Vector3(),maxima=new T.Vector3()
  const length=models.reduce((n,g)=>n+g.count,0)
  const matrices=new Float32Array(length*16),range=new Float32Array(length),radii=new Float32Array(length)
  const kind=new Uint16Array(length),inks=new Uint32Array(length)
  let slot=0
  for(let id=0;id<models.length;id++){
    const g=models[id]
    prepare(g,base,material)
    for(let j=0;j<g.count;j++,slot++){
      let radius=0
      const m=slot*16
      for(let axis=0;axis<3;axis++){
        for(let k=0;k<3;k++){
          const b=f16[g.basis[j*9+axis*3+k]]
          matrices[m+axis*4+k]=b
          radius+=b*b
        }
        matrices[m+12+axis]=g.origin[j*3+axis]
      }
      matrices[m+15]=1
      radius=Math.sqrt(radius)
      if(g.tag[j]){
        dynamic.push({tag:g.tag[j],index:j*3,g,local:new T.Matrix4().fromArray(matrices,m)})
        continue
      }
      let reach=g.end[j]*4||420
      if(g.style===2)reach=2100
      else if(g.style===7)reach=92
      else if(g.style===4||g.style===3)reach=clamp(48+radius*40,54,285)
      else if(radius>28)reach=Math.max(reach,1330)
      else if(radius>10)reach=Math.max(reach,630)
      else if(radius<.65)reach=Math.min(reach,48+radius*118)
      if(g.ni>8000)reach=Math.min(reach,320+radius*4)
      if(g.ni>22000)reach=Math.min(reach,255+radius*3)
      local.fromArray(matrices,m+12)
      const bucket=binAt(local.x,local.z)
      bucket.ids.push(slot)
      kind[slot]=id
      inks[slot]=j*3
      range[slot]=(reach+radius)**2
      radii[slot]=radius
      bucket.range=Math.max(bucket.range,reach+radius)
      bucket.bounds.expandByPoint(maxima.copy(local).addScalar(radius))
      bucket.bounds.expandByPoint(maxima.copy(local).addScalar(-radius))
    }
    g.basis=g.origin=g.end=null
  }
  signboards(base,meta.labels)
  const spawn=meta.start
  const position=new T.Vector3().fromArray(spawn,9)
  position.y=base.land.ground(position.x,position.z)+.714
  const vehicle=new T.Matrix4().makeRotationY(Math.atan2(spawn[6],spawn[8])).setPosition(position)
  function update(camera,subject={}){
    const body=(subject.body||vehicle).elements
    if(subject.hide)base.uni.carPose.value.set(1e4,1e4,0,1)
    else base.uni.carPose.value.set(body[12],body[14],body[8],body[10])
    const pos=camera.position
    const height=pos.y-base.land.grade(pos.x,pos.z)
    for(const group of models)group.mesh.count=0
    for(const bucket of clusters){
      const dx=pos.x-bucket.x,dz=pos.z-bucket.z
      if(dx*dx+dz*dz>(bucket.range+98)**2)continue
      if(!base.frustum.intersectsBox(bucket.bounds)&&dx*dx+dz*dz>22500)continue
      for(const k of bucket.ids){
        const m=k*16
        sphere.center.fromArray(matrices,m+12)
        const dist=pos.distanceToSquared(sphere.center)
        if(dist>range[k])continue
        sphere.radius=radii[k]
        if(dist>5600&&!base.frustum.intersectsSphere(sphere))continue
        send(models[kind[k]],unit.fromArray(matrices,m),inks[k])
      }
    }
    for(const part of dynamic){
      if(part.tag>5){
        for(const rig of subject.convoys?.[part.tag]||[])send(part.g,tmp.multiplyMatrices(rig,part.local),part.index)
        continue
      }
      if(subject.hide)continue
      if(part.tag===1)unit.copy(subject.body||vehicle)
      else{
        const i=part.tag-2
        if(subject.wheels)unit.copy(subject.wheels[i])
        else unit.copy(vehicle).multiply(tmp.makeTranslation(i<2?-.85:.85,-.282,i%2?1.28:-1.28))
      }
      send(part.g,tmp.multiplyMatrices(unit,part.local),part.index)
    }
    for(const group of models)flush(group)
    shadows?.render(camera,height)
  }
  return {meta,update,dispose(){shadows?.dispose()}}
}
