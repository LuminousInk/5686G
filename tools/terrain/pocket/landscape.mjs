import {verge} from './verge.mjs'
import * as T from 'three'
import * as s from './shaders.mjs'
import {clamp} from './land.mjs'

export const surfaces=['sky','rock','sand','gravel','bank','grit','noise','tar','road','wall','streets','brick','iron','ledge','grass','spall']

export function environment(land,images){
  const scene=new T.Scene()
  const uni={
    sun:{value:new T.Vector3(-.78,.498,-.37).normalize()},
    haze:{value:new T.Vector3(.845,.763,.661)},
    time:{value:0},dust:{value:0},
    invVP:{value:new T.Matrix4()},sunMatrix:{value:new T.Matrix4()},
    carPose:{value:new T.Vector4(1e4,1e4,0,1)},
    hasShadow:{value:0},shadowTex:{value:null},
  }
  const material=(vs,fs,opts={})=>new T.ShaderMaterial({uniforms:uni,vertexShader:vs,fragmentShader:fs,...opts})
  for(const [name,tex] of Object.entries(images)){
    tex.colorSpace=T.NoColorSpace
    tex.wrapS=name==='atlas'?T.ClampToEdgeWrapping:T.RepeatWrapping
    tex.wrapT=['sky','atlas'].includes(name)?T.ClampToEdgeWrapping:T.RepeatWrapping
    tex.magFilter=T.LinearFilter
    tex.minFilter=T.LinearMipmapLinearFilter
    tex.generateMipmaps=true
    tex.anisotropy=2
    tex.flipY=false
    tex.needsUpdate=true
    uni[name+'Map']={value:tex}
  }
  const sky=new T.Mesh(new T.PlaneGeometry(2,2),material(s.skyVertex,s.skyFragment,{depthWrite:false}))
  sky.frustumCulled=false
  sky.renderOrder=-8
  scene.add(sky)
  const heightTex=new T.DataTexture(land.heights,land.width,land.height,T.RedFormat,T.FloatType)
  heightTex.needsUpdate=true
  uni.heights={value:heightTex}
  const hill=material(s.terrainVertex,s.terrainFragment)
  const tiles=[]
  const positions=new Float32Array(33*33*3)
  const index=[]
  for(let z=0;z<=32;z++){
    for(let x=0;x<=32;x++){
      const i=z*33+x
      positions[i*3]=x*8
      positions[i*3+2]=z*8
      if(x<32&&z<32)index.push(i,i+33,i+1,i+33,i+34,i+1)
    }
  }
  const grid=new T.BufferGeometry()
  grid.setAttribute('position',new T.BufferAttribute(positions,3))
  grid.setIndex(index)
  const terrain=new T.InstancedMesh(grid,hill,400)
  terrain.frustumCulled=false
  terrain.renderOrder=-6
  terrain.instanceMatrix.setUsage(T.DynamicDrawUsage)
  const transform=new T.Matrix4()
  for(let x=-18;x<11;x++)for(let z=-32;z<37;z++){
    const px=x*256,pz=z*256
    tiles.push({x:px,z:pz,sphere:new T.Sphere(new T.Vector3(px+128,36,pz+128),225)})
  }
  scene.add(terrain)
  const roadMaterial=material(s.roadVertex,s.roadFragment,{side:T.DoubleSide,polygonOffset:true,polygonOffsetFactor:-1,polygonOffsetUnits:-1})
  const roads=[]
  function emit(route,first,last){
    const {path,half,circuit}=route
    const cuts=circuit?[-6.62,-6.28,-5.23,-4.9,-3.26,-1.83,0,1.83,3.26,4.9,5.23,6.28,6.62]:half>7?[-10.1,-8,-6.1,-4,-2,0,2,4,6.1,8,10.1]:[-7.1,-5,-2.5,0,2.5,5,7.1]
    const cols=cuts.length,count=(last-first+1)*cols
    const points=new Float32Array(count*3),uv=new Float32Array(count*3)
    const order=[]
    let j=0
    for(let i=first;i<=last;i++){
      const v=path[i]
      for(let k=0;k<cols;k++,j++){
        const across=cuts[k],x=v.x-across*v.dz,z=v.z+across*v.dx
        const margin=clamp((Math.abs(across)-half)/2.1,0,1)
        const y=circuit?land.grade(x,z)+.113:land.roadHeight(x,z)+.043-margin*.248
        points.set([x,y,z],j*3)
        uv.set([across,circuit?v.d/route.length*432:v.d,circuit?-half:half],j*3)
        if(i<last&&k+1<cols)order.push(j,j+cols,j+1,j+1,j+cols,j+cols+1)
      }
    }
    const geometry=new T.BufferGeometry()
    geometry.setAttribute('position',new T.BufferAttribute(points,3))
    geometry.setAttribute('station',new T.BufferAttribute(uv,3))
    geometry.setIndex(order)
    geometry.computeBoundingSphere()
    const mesh=new T.Mesh(geometry,roadMaterial)
    mesh.renderOrder=-5
    roads.push(mesh)
    scene.add(mesh)
  }
  for(const route of Object.values(land.roads)){
    if(route.rail)continue
    for(let first=0;first<route.path.length-1;first+=178){
      emit(route,first,Math.min(route.path.length-1,first+178))
    }
  }
  // RemnantPools from the scene follow the cut banks at all three bridge sites.
  const scrub=verge({scene,material,land})
  const frustum=new T.Frustum(),view=new T.Matrix4()
  const palette=new T.Vector3()
  function update(camera,time,storm){
    camera.updateMatrixWorld()
    scrub(camera)
    const pos=camera.position
    view.multiplyMatrices(camera.projectionMatrix,camera.matrixWorldInverse)
    frustum.setFromProjectionMatrix(view)
    uni.invVP.value.copy(camera.matrixWorld).setPosition(0,0,0).multiply(camera.projectionMatrixInverse)
    uni.time.value=time
    uni.dust.value=storm
    const north=clamp((-pos.z-4800)/840,0,1)
    const salt=clamp((pos.x-560)/610,0,1)*clamp((pos.z-3850)/960,0,1)
    uni.haze.value.set(.848,.761,.667).lerp(palette.set(.675,.684,.601),north).lerp(palette.set(.857,.679,.536),salt)
    let n=0
    const limit=2130+Math.max(pos.y,0)*.265
    for(const t of tiles){
      if(t.sphere.center.distanceToSquared(pos)>(limit+221)**2||!frustum.intersectsSphere(t.sphere))continue
      if(n===400)break
      terrain.setMatrixAt(n++,transform.makeTranslation(t.x,0,t.z))
    }
    terrain.count=n
    terrain.instanceMatrix.needsUpdate=true
    for(const road of roads)road.visible=road.geometry.boundingSphere.center.distanceToSquared(pos)<limit*limit
  }
  return {scene,uni,material,update,frustum,land}
}
