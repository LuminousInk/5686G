// Clip each of the two independent elevation meshes to its own side of
// the viewport. Camera matrices, image scale and route overlays are shared.
export function compare(main,source,build,redraw){
 const layer={enabled:false,percent:50,model:null}
 if(!source)return layer
 const button=document.createElement('button')
 button.id='compare'
 button.setAttribute('aria-pressed','false')
 button.innerText='Compare'
 button.title='Compare elevation before and after the terrain pass'
 document.querySelector('footer').insertBefore(button,document.querySelector('footer p'))
 const split=document.createElement('div')
 split.id='splitView'
 split.hidden=true
 split.innerHTML=`<div id="swipe" tabindex="0" role="slider" aria-valuemin="0" aria-valuemax="100" aria-valuenow="50" aria-label="Extent of previous terrain">
 <span id="leftTag">Before</span><span id="rightTag">After</span>
 <span class="knob" aria-hidden="true">‹&nbsp; ›</span></div>`
 main.appendChild(split)
 const handle=split.firstElementChild
 function move(percent){
  layer.percent=Math.max(0,Math.min(100,percent))
  handle.style.left='clamp(12px,'+layer.percent+'%,100% - 12px)'
  handle.setAttribute('aria-valuenow',String(Math.round(layer.percent)))
  document.getElementById('leftTag').hidden=innerWidth*layer.percent/100<85
  document.getElementById('rightTag').hidden=innerWidth*(100-layer.percent)/100<85
  redraw()
 }
 const pointer=e=>move(100*e.clientX/innerWidth)
 handle.onpointerdown=e=>{handle.setPointerCapture(e.pointerId);pointer(e)}
 handle.onpointermove=e=>{if(handle.hasPointerCapture(e.pointerId))pointer(e)}
 handle.onkeydown=e=>{
  if(e.key==='ArrowLeft')move(layer.percent-3)
  else if(e.key==='ArrowRight')move(layer.percent+3)
  else if(e.key==='Home')move(0)
  else if(e.key==='End')move(100)
  else return
  e.preventDefault()
 }
 const image=new Image()
 button.onclick=async()=>{
  if(!layer.model){
   button.disabled=true
   image.src='data:image/png;base64,'+source.map
   try{
    await image.decode()
    layer.model=build(source,image)
   }finally{button.disabled=false}
  }
  layer.enabled=!layer.enabled
  split.hidden=!layer.enabled
  button.setAttribute('aria-pressed',String(layer.enabled))
  button.innerText=layer.enabled?'Done':'Compare'
  if(layer.enabled)move(50)
  else{
   layer.model.chunk.visible=false
   redraw()
  }
 }
 return layer
}
