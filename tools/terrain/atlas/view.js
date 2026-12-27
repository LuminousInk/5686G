import {profiles} from './profile.js'
import {model} from './model.js'
import {compare} from './compare.js'
import {installFilm} from './film.js'
import * as T from 'three'
import {OrbitControls} from 'three/addons/controls/OrbitControls.js'
const $=id=>document.getElementById(id), main=document.querySelector('main')
const vec=(...v)=>new T.Vector3(...v)
const image=new Image()
image.onload=()=>{try{start()}catch(e){console.error(e);fallback()}}
image.onerror=fallback
image.src='data:image/png;base64,'+survey.map
function fallback(){
 $('fallback').style.display='block'
 $('fallback').append(image)
 for(let el of document.querySelectorAll('canvas,aside,section,footer,#compass,#tags'))el.remove()
 $('status').textContent='Static relief · WebGL 2 unavailable'
}
function start(){
 const scene=new T.Scene(), camera=new T.PerspectiveCamera(40,innerWidth/innerHeight,2,64000)
 const renderer=new T.WebGLRenderer({antialias:true,alpha:true,powerPreference:'high-performance'})
 const canvas=renderer.domElement
 main.insertBefore(canvas,$('tags'));canvas.setAttribute('aria-label','Three-dimensional terrain map')
 const controls=new OrbitControls(camera,canvas)
 controls.minDistance=330;controls.maxDistance=32000;controls.maxPolarAngle=Math.PI*.485
 controls.screenSpacePanning=false
 function build(data,img){
  const tile=model(data,img)
  scene.add(tile.chunk)
  return tile
 }
 const current=build(survey,image), height=current.height
 const split=compare(main,survey.before,build,draw)
 const section=profiles(main,canvas,camera,current,split,draw)
 let exaggeration=2.5,flight=false,clock=0,previous=0,step=-1,change,active=-1
 const aliases={2:'Waco',4:'New Austin',9:'Poseidon',10:'Canyon Dam',11:'Gruene',13:'San Antone',15:'Fort Worth',16:'Comanche Peak',17:'Paluxy Canyon',20:'Dallas'}
 const pins=survey.places.map(([name,x,z],i)=>{
  let b=document.createElement('button');b.textContent=aliases[i]||name;b.title=name;b.onclick=()=>go(i)
  $('tags').append(b);$('places').add(new Option(name,i))
  const ix=Math.round((x+3460)*313/5000),iz=Math.round((z+6830)*912/14589)
  return {b,name,x:x+960,z:z-464.5,h:height[iz*314+ix]/10,vertex:iz*314+ix}
 })
 const marker=document.createElement('div')
 marker.id='target';marker.hidden=true
 main.append(marker)
 let custom=null
 function inspect(title,[x,z]){
  section.close();stop();active=-1;clock=0;step=-1;$('play').textContent='▶︎   Fly route'
  $('places').value=''
  $('track').style.transform='scaleX(0)'
  const ix=Math.round((x+3460)*313/5000),iz=Math.round((z+6830)*912/14589)
  custom=vec(x+960,height[iz*314+ix]/10,z-464.5)
  const pt=custom.clone()
  pt.y*=exaggeration
  $('key').textContent='FILM LOCATION'
  $('pin').textContent=title
  change={start:performance.now(),from:camera.position.clone(),to:pt.clone().add(vec(pt.x>0?-768:768,930,pt.z>0?-570:570)),at:controls.target.clone(),pt}
  requestAnimationFrame(move)
 }
 installFilm(image,stop,inspect)
 const route=[12,10,9,4,0,2,17,15,20]
 const short=['Mission Flats','Crimson Hollow','Brazos Scorch','New Austin','Central Iron Belt','Waco','Paluxy Canyon','Fort Worth','Dallas']
 const reduced=matchMedia('(prefers-reduced-motion: reduce)').matches
 const aim=i=>vec(pins[i].x,pins[i].h*exaggeration,pins[i].z)
 function reset(){
  section.close();stop();custom=null;change=null;active=-1;clock=0;step=-1
  $('play').textContent='▶︎   Fly route'
  $('key').textContent='RELIEF MODEL';$('pin').textContent='All regions';$('places').value=''
  $('track').style.transform='scaleX(0)'
  const vertical=innerWidth/innerHeight<1.21
  const dist=vertical?Math.max(28400,13700/camera.aspect):Math.max(13800,23500/camera.aspect)
  camera.position.copy(vertical?vec(.064,.90,.43):vec(.55,.833,.048)).normalize().multiplyScalar(dist)
  controls.target.set(0,0,0);controls.update();draw()
 }
 function stop(){
  flight=false;previous=0;change=null;$('play').textContent=clock>0?'▶︎   Resume':'▶︎   Fly route'
 }
 function go(i){
  section.close();stop();custom=null;active=i;clock=0;step=-1;$('play').textContent='▶︎   Fly route'
  $('track').style.transform='scaleX(0)';$('places').value=i
  const p=pins[i],pt=aim(i);$('key').textContent='LANDMARK   '+String(i+1).padStart(2,'0')
  $('pin').textContent=p.name
  change={start:performance.now(),from:camera.position.clone(),to:pt.clone().add(vec(p.x>0?-1300:1300,1250,p.z>0?-740:740)),at:controls.target.clone(),pt}
  requestAnimationFrame(move)
 }
 function move(t){
  if(!change)return
  let {start,from,to,at,pt}=change,u=reduced?1:T.MathUtils.smoothstep(t-start,0,1100)
  controls.target.lerpVectors(at,pt,u);camera.position.lerpVectors(from,to,u)
  controls.update();draw()
  if(u<1)requestAnimationFrame(move);else change=null
 }
 function tick(t){
  if(!flight)return
  if(previous)clock+=Math.min(350,t-previous);previous=t
  const a=clock/3400,i=Math.floor(a),u=a-i
  if(i>=route.length){reset();return}
  if(i!==step){
   step=i;active=route[i];$('pin').textContent=short[i];$('places').value=active
   $('key').textContent='ROUTE   0'+(i+1)+'  /  09'
  }
  let dest=aim(route[i]),src=i?aim(route[i-1]):dest.clone().add(vec(0,0,1250))
  let q=T.MathUtils.smootherstep(u,0,.78)
  controls.target.lerpVectors(src,dest,q)
  let offset=1.2+Math.cos(a*.71)*.83
  let extent=1770+Math.sin(q*Math.PI)*900
  camera.position.copy(controls.target).add(vec(extent*Math.sin(offset),1230+Math.sin(q*Math.PI)*2300,extent*Math.cos(offset)))
  controls.update();draw();$('track').style.transform='scaleX('+(a/route.length)+')'
  requestAnimationFrame(tick)
 }
 function draw(){
  function render(tile){
   tile.geo.setIndex(controls.getDistance()>7950?tile.overview:tile.fullIndex)
   tile.chunk.scale.y=exaggeration
   renderer.render(scene,camera)
  }
  const cut=Math.round(innerWidth*split.percent/100)
  if(split.enabled){
   renderer.setScissorTest(true)
   renderer.setScissor(0,0,cut,innerHeight)
   current.chunk.visible=false
   split.model.chunk.visible=true
   render(split.model)
   current.chunk.visible=true
   split.model.chunk.visible=false
   renderer.setScissor(cut,0,innerWidth-cut,innerHeight)
   render(current)
   renderer.setScissorTest(false)
  }else render(current)
  const ends=section.paint(exaggeration,cut) || []
  const occupied=[]
  marker.hidden=true
  if(custom){
   const aim=custom.clone()
   aim.y*=exaggeration
   aim.project(camera)
   if(aim.z>0 && aim.z<1){
    const x=(aim.x+1)*innerWidth/2,y=(1-aim.y)*innerHeight/2
    marker.hidden=false
    marker.style.transform='translate('+Math.round(x-12)+'px,'+Math.round(y-12)+'px)'
    occupied.push({x:x-16,y,w:32})
   }
  }
  const sparse=[0,2,4,9,13,15,17,20,10,5]
  const order=[...new Set([active,...sparse,...pins.keys()])].filter(i=>i>=0)
  for(let i of order){
   const p=pins[i],pt=aim(i).project(camera)
   if(split.enabled&&(pt.x+1)*innerWidth*.5<cut){
    pt.set(p.x,split.model.height[p.vertex]*exaggeration/10,p.z).project(camera)
   }
   let x=(pt.x+1)*innerWidth/2,y=(1-pt.y)*innerHeight/2
   const w=p.b.textContent.length*6.82+26
   let hide=pt.z>1 || pt.z<0 || x<12 || x>innerWidth-w || y<60 || y>innerHeight-85
   if(i!==active)hide=hide||(controls.getDistance()>7600&&!sparse.includes(i))||occupied.some(r=>r.x<x+w+5&&x<r.x+r.w+6&&Math.abs(r.y-y)<27)
   if(y<145&&(x<220||x>innerWidth-285))hide=true
   if(survey.film&&((innerWidth<831&&x>innerWidth-160&&y<178)||(innerWidth>=831&&x>innerWidth-660&&y<100)))hide=true
   if(innerWidth<700&&y>innerHeight-150&&x<300)hide=true
   if(innerWidth>=700&&y>innerHeight-159&&x<341)hide=true
   if(split.enabled&&x<cut+25&&x+w>cut-20)hide=true
   const tagY=innerHeight*(innerWidth<=830 ? .23 : .21)+15
   if(split.enabled&&Math.abs(y-tagY)<30&&x<cut+96&&x+w>cut-89)hide=true
   if(ends.some(([u,v])=>u>x-20&&u<x+w+8&&Math.abs(v-y)<21))hide=true
   p.b.hidden=hide
   if(!hide){occupied.push({x,y,w});p.b.style.transform='translate('+Math.round(x-9)+'px,'+Math.round(y-13)+'px)'}
  }
  $('compass').style.transform='rotate('+(controls.getAzimuthalAngle()-.401)+'rad)'
 }
 $('home').onclick=reset
 $('places').onchange=e=>e.target.value===''?reset():go(+e.target.value)
 $('height').onclick=()=>{
  exaggeration=exaggeration===1?2.5:1;$('height').textContent='Height   '+exaggeration+'×';draw()
 }
 $('play').onclick=()=>{
  if(flight){stop();return}section.close();custom=null;change=null;flight=true;$('play').textContent='Ⅱ   Pause';requestAnimationFrame(tick)
 }
 controls.addEventListener('start',stop)
 controls.addEventListener('change',()=>{if(!flight&&!change)draw()})
 function resize(){
  renderer.setPixelRatio(Math.min(devicePixelRatio,1.75))
  renderer.setSize(innerWidth,innerHeight);camera.aspect=innerWidth/innerHeight;camera.updateProjectionMatrix()
  if(!flight&&!custom&&active<0)reset();else draw()
 }
 window.addEventListener('resize',resize);resize()
 $('status').remove()
}
