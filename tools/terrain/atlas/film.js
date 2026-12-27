// The map and film can be packed into a single offline file. The browser
// decodes the original recording, while the locator follows the camera marks.
const el=id=>document.getElementById(id)
const number=i=>String(i+1).padStart(2,'0')
const pos=(a,b,c,t)=>a*(1-t)**2+2*t*(1-t)*b+c*t*t
function sample(points,i,t) {
 const axis=k=>pos(points[i][k],points[i+1][k],points[i+2][k],t)
 return [axis(0),axis(2)]
}

export function installFilm(image,stop,explore){
 if(!survey.film)return
 const {clips}=survey.film
 const watch=document.createElement('button')
 watch.id='watch'
 watch.textContent='Watch flythrough'
 document.querySelector('aside').prepend(watch)
 const panel=document.createElement('dialog')
 panel.id='theatre'
 panel.setAttribute('aria-label','In-game terrain flythrough')
 panel.innerHTML=`<div class="filmBar"><b>LONE STAR &nbsp; / &nbsp; TERRAIN TOUR</b><button id="closeFilm">Close &nbsp; ×</button></div>
 <div class="reel"><div><video id="movie" controls playsinline aria-label="Recorded in-game flythrough"></video>
 <nav id="chapters" aria-label="Film chapters"></nav></div>
 <div class="locate"><div id="locator"><div id="sheet"></div></div>
 <button id="inspect">View on map</button></div></div>`
 document.body.append(panel)
 const video=el('movie'), sheet=el('sheet'), layer=el('locator')
 const backdrop=image.cloneNode()
 backdrop.alt='Texas corridor'
 sheet.append(backdrop)
 const move=(dot,[x,z])=>{
  dot.style.left=(x+3460)*100/5000+'%'
  dot.style.top=(z+6830)*100/14589+'%'
 }
 const buttons=clips.map((clip,i)=>{
  const dot=document.createElement('div')
  dot.className='point'
  move(dot,sample(clip.points,0,.5))
  sheet.append(dot)
  const b=document.createElement('button'), num=document.createElement('b')
  num.textContent=number(i)
  b.append(num,document.createTextNode(clip.title))
  b.onclick=()=>seek(i)
  el('chapters').append(b)
  return b
 })
 const eye=document.createElement('div')
 eye.className='eye'
 sheet.append(eye)
 let active=-1
 function update(){
  const time=video.currentTime
  let i=clips.findIndex(c=>time<c.end)
  if(i<0)i=clips.length-1
  if(i!==active){
   active=i
   buttons.forEach((b,j)=>b.setAttribute('aria-current',String(j===i)))
  }
  const clip=clips[i], t=Math.max(0,Math.min(1,(time-clip.start)/(clip.end-clip.start)))
  const p=sample(clip.points,0,t), q=sample(clip.points,3,t)
  move(eye,p)
  eye.style.transform='translate(-50%,-50%) rotate('+Math.atan2(q[1]-p[1],q[0]-p[0])+'rad)'
 }
 function fit(){
  const wide=layer.clientWidth>layer.clientHeight
  sheet.style.width=(wide?layer.clientHeight:layer.clientWidth)+'px'
  sheet.style.height=(wide?layer.clientWidth:layer.clientHeight)+'px'
  sheet.style.transform='translate(-50%,-50%) rotate('+(wide?90:0)+'deg)'
 }
 new ResizeObserver(fit).observe(layer)
 function seek(i){
  if(i<0||i>=clips.length)return
  video.currentTime=clips[i].start+.002
  update()
  video.play().catch(()=>{})
 }
 watch.onclick=()=>{
  stop()
  if(!video.src){
   // Chunks preserve byte boundaries (base64 input length divisible by four).
   const pieces=[],raw=survey.film.mp4
   for(let i=0;i<raw.length;i+=32768){
    const part=atob(raw.slice(i,i+32768)), data=new Uint8Array(part.length)
    for(let j=0;j<data.length;j++)data[j]=part.charCodeAt(j)
    pieces.push(data)
   }
   video.src=URL.createObjectURL(new Blob(pieces,{type:'video/mp4'}))
   delete survey.film.mp4
  }
  panel.showModal()
  fit()
  if(video.ended)video.currentTime=0
  update()
  video.play().catch(()=>{})
 }
 function close(){video.pause();panel.close()}
 el('closeFilm').onclick=close
 panel.addEventListener('cancel',()=>video.pause())
 panel.addEventListener('close',()=>video.pause())
 panel.addEventListener('keydown',event=>{
  if(event.altKey||event.metaKey||event.ctrlKey)return
  if(event.key==='ArrowRight')seek(active+1)
  else if(event.key==='ArrowLeft')seek(active-1)
  else if(/^[1-8]$/.test(event.key))seek(Number(event.key)-1)
  else return
  event.preventDefault()
 })
 video.addEventListener('timeupdate',update)
 video.addEventListener('seeked',update)
 el('inspect').onclick=()=>{
  const clip=clips[active]
  close()
  explore(clip.title,sample(clip.points,3,.5))
 }
}
