import * as T from 'three'
import {unpack} from './land.mjs'
import {environment} from './landscape.mjs'
import {populate} from './lots.mjs'
import {Ride} from './ride.mjs'

const assets=__RENDER_ASSETS__
const root=new URL('./quick/',import.meta.url)
const next=()=>new Promise(resolve=>requestAnimationFrame(resolve))
async function get(part,signal){
  for(let attempt=0;attempt<3;attempt++){
    try{
      const response=await fetch(new URL(part.url,root),{signal,cache:attempt?'reload':'default'})
      if(!response.ok)throw Error('The download returned '+response.status)
      let data=await response.arrayBuffer()
      const prefix=new Uint8Array(data,0,Math.min(2,data.byteLength))
      if(prefix[0]===31&&prefix[1]===139){
        const stream=new Response(data).body.pipeThrough(new DecompressionStream('gzip'))
        data=await new Response(stream).arrayBuffer()
      }
      if(data.byteLength!==part.size)throw Error('Incomplete download')
      const sha=await crypto.subtle.digest('SHA-256',data)
      const hex=Array.from(new Uint8Array(sha),x=>x.toString(16).padStart(2,'0')).join('')
      if(hex!==part.sha)throw Error('The download could not be verified')
      return data
    }catch(err){
      if(signal.aborted||attempt===2)throw Error('Part of the map could not be downloaded. Refresh and try again. '+err.message)
      await new Promise(resolve=>setTimeout(resolve,310*2**attempt))
    }
  }
}
async function load(stage){
  const files=Object.entries(assets)
  const total=files.flatMap(([,x])=>x.parts).reduce((sum,x)=>sum+x.bytes,0)
  const images={},binary={}
  let done=0
  const controller=new AbortController()
  const jobs=[]
  for(const [name,descriptor] of files){
    if(!descriptor.image)binary[name]=new Uint8Array(descriptor.size)
    for(const part of descriptor.parts)jobs.push({part,name,descriptor})
  }
  const mb=n=>(n/1048576).toFixed(1)
  async function worker(){
    while(jobs.length){
      const {part,name,descriptor}=jobs.shift()
      const raw=await get(part,controller.signal)
      if(descriptor.image){
        const blob=new Blob([raw],{type:'image/webp'})
        let img
        if(globalThis.createImageBitmap){
          try{img=await createImageBitmap(blob,{colorSpaceConversion:'none',premultiplyAlpha:'none'})}
          catch{ /* Some browsers do not decode WebP via ImageBitmap. */ }
        }
        if(!img){
          img=new Image()
          img.src=URL.createObjectURL(blob)
          try{await img.decode()}finally{URL.revokeObjectURL(img.src)}
        }
        images[name]=new T.Texture(img)
      }else binary[name].set(new Uint8Array(raw),part.start)
      done+=part.bytes
      stage('Loading Texas',.03+.73*done/total,mb(done)+' of '+mb(total)+' MiB')
    }
  }
  try{await Promise.all([worker(),worker(),worker()])}
  catch(err){controller.abort();throw err}
  return {binary,images}
}

export async function start({canvas,stage,fail,sound,control,atlas}){
  const small=(navigator.deviceMemory||8)<4
  const renderer=new T.WebGLRenderer({canvas,powerPreference:'high-performance',alpha:false,antialias:!small})
  const context=renderer.getContext()
  if(context.getParameter(context.MAX_TEXTURE_SIZE)<2048)throw Error('This device cannot display the terrain textures.')
  renderer.debug.onShaderError=()=>{throw Error('The graphics driver could not prepare the terrain. Enable hardware acceleration or try another device.')}
  const {binary,images}=await load(stage)
  stage('Surveying the roads',.8,'Reading the terrain and bridge decks…')
  await next()
  const land=unpack(binary.land)
  delete binary.land
  const base=environment(land,images)
  stage('Placing the towns',.86,'Setting up buildings, traffic and landmarks…')
  await next()
  const lots=populate(base,binary.towns,renderer,{shadowSize:small?512:1024})
  delete binary.towns
  const ride=new Ride(land,lots.meta)
  const {camera}=ride
  let previous=0,lastWidth=0,lastHeight=0,frame,closed=false
  function shutdown(){
    if(closed)return
    closed=true
    cancelAnimationFrame(frame)
    sound?.dispose()
    lots.dispose()
    renderer.dispose()
  }
  function render(){
    if(!canvas.width||!canvas.height)return
    const changed=canvas.width!==lastWidth||canvas.height!==lastHeight
    if(ride.paused&&!changed)return
    if(changed){
      lastWidth=canvas.width
      lastHeight=canvas.height
      renderer.setSize(lastWidth,lastHeight,false)
      camera.aspect=lastWidth/lastHeight
      camera.updateProjectionMatrix()
    }
    base.update(camera,ride.time,ride.dust)
    lots.update(camera,ride.player)
    renderer.render(base.scene,camera)
  }
  function tick(stamp){
    if(closed)return
    try{
      const dt=previous?(stamp-previous)*.001:0
      previous=stamp
      ride.advance(dt,ride.controls(control))
      sound?.update(ride)
      render()
      frame=requestAnimationFrame(tick)
    }catch(err){shutdown();fail(err)}
  }
  stage('Opening I-35',.95,'Lighting Sunset Service…')
  await next()
  render()
  if(context.isContextLost())throw Error('The graphics driver was interrupted. Close other tabs and try again.')
  atlas(JSON.stringify(ride.places))
  document.addEventListener('visibilitychange',()=>{
    previous=0
    if(document.hidden)sound?.update({paused:true})
  })
  window.addEventListener('pagehide',e=>{if(!e.persisted)shutdown()})
  canvas.addEventListener('webglcontextlost',shutdown,{once:true})
  frame=requestAnimationFrame(tick)
  return {shutdown}
}
