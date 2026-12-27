import * as T from 'three'

const clamp=T.MathUtils.clamp
const signed=v=>(Math.round(v)>0?'+':'')+Math.round(v)+' m'
const unpack=b64=>new Int16Array(Uint8Array.from(atob(b64),c=>c.charCodeAt(0)).buffer)

// Same north-east to south-west triangle diagonal as the atlas mesh.
// Sample the full grid even when the overview swaps to a coarse index.
function sample(data,x,z){
 const u=clamp((x+2500)*313/5000,0,312.999999)
 const v=clamp((z+7294.5)*912/14589,0,911.999999)
 const i=Math.floor(u)+Math.floor(v)*314,s=u%1,t=v%1
 return (s+t<=1 ? data[i]*(1-s-t)+data[i+1]*s+data[i+314]*t
       : data[i+315]*(s+t-1)+data[i+314]*(1-s)+data[i+1]*(1-t))/10
}

export function profiles(main,canvas,camera,current,split,redraw){
 const ray=new T.Raycaster()
 let anchor,selection,previous
 const panel=document.createElement('div')
 panel.id='profile'
 panel.hidden=true
 panel.innerHTML='<button title="Close profile" aria-label="Close profile">×</button><div aria-live="polite"></div>'
 main.appendChild(panel)
 const trace=document.createElementNS('http://www.w3.org/2000/svg','svg')
 trace.id='transect'
 main.appendChild(trace)
 const close=()=>{
  selection=null
  panel.hidden=true
  trace.replaceChildren()
 }
 panel.querySelector('button').onclick=close
 window.addEventListener('keydown',e=>{
  if(e.key==='Escape'&&!document.querySelector('dialog[open]'))close()
 })
 function measure(x,z){
  const a=clamp(x-500,-2500,1500)
  const xs=Array.from({length:101},(_,i)=>a+i*10)
  const series=data=>xs.map(p=>sample(data,p,z))
  const after=series(current.height)
  if(survey.before&&!previous)previous=split.model?.height || unpack(survey.before.elev)
  const before=previous?series(previous):[]
  const all=after.concat(before),max=Math.max(...all),min=Math.min(...all)
  const range=h=>Math.round(Math.max(...h)-Math.min(...h))+' m'
  const level=h=>73-65*(h-min)/Math.max(max-min,1)
  const line=h=>h.map((v,i)=>(i?'L':'M')+(10+i*3)+' '+level(v).toFixed(1)).join('')
  const altitude=sample(current.height,x,z),dot=10+.30*(x-a)
  selection={x,z,xs,after,before}
  const label=before.length?
   '<span>Before &nbsp;'+range(before)+'</span> &nbsp; After &nbsp;'+range(after):range(after)
  const prior=before.length?'<path d="'+line(before)+'" stroke="#afe1d9" stroke-width="1.7" stroke-dasharray="4 3"/>':''
  panel.lastElementChild.innerHTML=`
   <b>1 KM CROSS SECTION</b>
   <p><strong>${signed(altitude)}</strong> relative to Brazos Boneyard</p>
   <svg viewBox="0 0 320 90" role="img" aria-label="Terrain elevation along the marked line">
    <g stroke="#ddd1ae35" fill="none"><path d="M10 8H310M10 40H310M10 73H310"/></g>
    <path d="${line(after)}V74H10Z" fill="#efb25a25"/>
    <g fill="none">${prior}<path d="${line(after)}" stroke="#ffbc59" stroke-width="2.3"/>
     <path d="M${dot} 6V74" stroke="#fff0cb" stroke-opacity=".64"/></g>
    <circle cx="${dot}" cy="${level(altitude)}" r="3.5" fill="#fff4cf" stroke="#251a11"/>
    <g font-family="monospace" font-size="11" fill="#ebdfc9"><text x="7" y="87">A</text>
     <text x="305" y="87">B</text><text x="160" y="87" text-anchor="middle">500 m</text></g>
   </svg>
   <p class="ranges">High to low &nbsp; ${label}</p>`
  panel.hidden=false
  redraw()
 }
 function paint(scale,cut){
  if(!selection)return
  const {x,z,xs,after,before}=selection
  const project=(xm,h)=>{
   const pt=new T.Vector3(xm,scale*h,z).project(camera)
   return [(1+pt.x)*.5*innerWidth,(1-pt.y)*.5*innerHeight,pt.z]
  }
  const point=(xm,h,h0)=>{
   let p=project(xm,h)
   if(split.enabled&&p[0]<cut)p=project(xm,h0)
   return p
  }
  const path=xs.map((xm,i)=>point(xm,after[i],before[i]))
  const [u,v,d]=point(x,sample(current.height,x,z),previous&&sample(previous,x,z))
  if(d<0||d>1||u<0||v<0||u>innerWidth||v>innerHeight){
   trace.replaceChildren()
   panel.hidden=true
   return
  }
  panel.hidden=false
  panel.classList.toggle('left',u>innerWidth*.58)
  panel.classList.toggle('above',v>innerHeight*.55)
  let markup='',pen=false
  for(let [a,b,h] of path){
   if(h<0||h>1){pen=false;continue}
   markup+=(pen?'L':'M')+a.toFixed(1)+' '+b.toFixed(1)
   pen=true
  }
  const end=([a,b,h],name)=>h>1||h<0?'':`
   <g transform="translate(${a} ${b})"><circle r="9" fill="#151d1d" stroke="#f5dfac"/>
    <text text-anchor="middle" y="4" font-size="11" fill="#fff1d8">${name}</text></g>`
  trace.innerHTML=`<path d="${markup}" fill="none" stroke="#161718" stroke-width="4"/>
   <path d="${markup}" fill="none" stroke="#fff1b8" stroke-width="2"/>
   ${end(path[0],'A')}${end(path[100],'B')}
   <circle cx="${u}" cy="${v}" r="5" stroke="#121719" stroke-width="2" fill="#ffc068"/>`
  return [path[0],path[100],[u,v,d]]
 }
 canvas.addEventListener('pointerdown',e=>{
  anchor=(e.button===0&&e.isPrimary)?[e.clientX,e.clientY]:null
 })
 canvas.addEventListener('pointercancel',()=>anchor=null)
 canvas.addEventListener('pointerup',e=>{
  if(!anchor||e.button!==0||Math.hypot(e.clientX-anchor[0],e.clientY-anchor[1])>5)return
  anchor=null
  const tile=split.enabled && e.clientX/innerWidth<split.percent/100 ? split.model : current
  ray.setFromCamera({x:e.clientX*2/innerWidth-1,y:1-e.clientY*2/innerHeight},camera)
  const hit=ray.intersectObject(tile.chunk,false)[0]
  if(hit)measure(hit.point.x,hit.point.z)
  else close()
 })
 return {paint,close}
}
