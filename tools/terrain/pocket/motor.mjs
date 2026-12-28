// Procedural engine pulses, tyre noise and a crosswind. No media is fetched.
// Call synchronously on the launch gesture so mobile audio can be unlocked.
export function ignition(){
  const Context=globalThis.AudioContext||globalThis.webkitAudioContext
  if(!Context)return null
  const ctx=new Context()
  ctx.resume().catch(()=>{})
  const master=ctx.createGain()
  master.gain.value=0
  master.connect(ctx.destination)
  const wind=ctx.createBiquadFilter()
  wind.type='bandpass'
  wind.frequency.value=340
  wind.Q.value=.58
  const s=ctx.createGain()
  wind.connect(s).connect(master)
  const loop=ctx.createBuffer(1,ctx.sampleRate*3,ctx.sampleRate)
  const data=loop.getChannelData(0)
  for(let i=0;i<data.length;i++)data[i]=Math.random()*2-1
  const noise=ctx.createBufferSource()
  noise.buffer=loop
  noise.loop=true
  noise.connect(wind)
  noise.start()
  const core=ctx.createGain()
  const low=ctx.createBiquadFilter()
  low.type='lowpass'
  low.frequency.value=194
  low.Q.value=.65
  low.connect(core).connect(master)
  // Slightly uneven firing intervals prevent a pure, sustained test tone.
  const motor=ctx.createBufferSource()
  const idle=ctx.createBuffer(1,Math.round(ctx.sampleRate*.382),ctx.sampleRate)
  const samples=idle.getChannelData(0)
  for(let i=0;i<20;i++){
    const start=Math.floor(((i+.055*Math.sin(i*4.21))/20)*samples.length)
    const duration=ctx.sampleRate*.031
    for(let j=0;j<duration;j++){
      const k=(start+j)%samples.length,t=j/duration
      samples[k]+=(Math.sin(t*(20.-4*t))+.32*(Math.random()-.5))*Math.exp(-4*t)*(.73+.23*Math.random())
    }
  }
  motor.buffer=idle
  motor.loop=true
  motor.connect(low)
  motor.start()
  let audible=false
  const set=(param,v)=>param.setTargetAtTime(v,ctx.currentTime,.087)
  return {
    update(ride){
      const active=!ride.muted&&!ride.paused
      if(active!==audible){
        audible=active
        if(active&&ctx.state==='suspended')ctx.resume().catch(()=>{})
        set(master.gain,active?.38:0)
      }
      if(!active)return
      const speed=Math.abs(ride.speed),air=ride.airMotion.length()
      const gear=1+Math.min(4,Math.floor(speed/9))
      set(motor.playbackRate,.92+.28*speed/(1+.55*(gear-1))+.144*Math.abs(ride.input[1]))
      set(core.gain,ride.flying?0:.135+.047*Math.abs(ride.input[1]))
      set(low.frequency,159+7*speed)
      set(wind.frequency,235+6*speed+2.2*air+376*ride.dust+33*Math.sin(ride.time*.8))
      set(s.gain,.056+speed*(ride.rough?.007:.0034)+air*.00124+ride.dust*.227)
    },
    dispose(){ctx.close().catch(()=>{})}
  }
}
