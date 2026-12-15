'use strict'
const $=s=>document.querySelector(s)
const modal=$('#modal'),battle=$('#battle'),home=$('#home'),field=$('#field'),ctx=field.getContext('2d')
const prefs={music:35,effects:70,muted:false,reduce:matchMedia('(prefers-reduced-motion:reduce)').matches,stars:[]}
try{Object.assign(prefs,JSON.parse(localStorage.getItem('swarmbound1')))}catch{}
function save(){
  try{localStorage.setItem('swarmbound1',JSON.stringify(prefs))}catch{}
  document.body.classList.toggle('reduce',prefs.reduce)
}
save()
const imgs={}
for(const key of ['units','worker','atlas',...landscapes]){
  imgs[key]=new Image()
  imgs[key].src='assets/'+key+'.webp'
}
// Plucked score and short feedback motifs use separate gain controls.
let audio,music,effects,beat=0,clock=0
function volume(){
  if(!audio)return
  for(const [channel,level] of [[music,prefs.music],[effects,prefs.effects]])channel.gain.setTargetAtTime(prefs.muted?0:level/100,audio.currentTime,.03)
}
function tone(freq,length,gain=.14,type='sine',to=freq,delay=0,bus=effects){
  if(!audio||prefs.muted||document.hidden)return
  const osc=audio.createOscillator(),env=audio.createGain(),t=audio.currentTime+delay
  osc.type=type
  osc.frequency.setValueAtTime(freq,t)
  osc.frequency.exponentialRampToValueAtTime(to,t+length)
  env.gain.setValueAtTime(0,t)
  env.gain.linearRampToValueAtTime(gain,t+Math.min(.025,length/5))
  env.gain.exponentialRampToValueAtTime(.0001,t+length)
  osc.connect(env).connect(bus)
  osc.start(t)
  osc.stop(t+length+.01)
}
function unlock(){
  if(!window.AudioContext)return
  if(!audio){
    audio=new AudioContext()
    music=audio.createGain()
    effects=audio.createGain()
    music.connect(audio.destination)
    effects.connect(audio.destination)
    volume()
  }
  if(audio.state==='suspended')audio.resume()
}
function score(){
  if(!audio||audio.currentTime<clock||document.hidden)return
  const fighting=game&&!modal.open&&running
  const chord=[[50,57,62,66,69,74],[45,52,61,64,69,73],[47,54,62,66,71,74],[43,50,59,62,67,71]][(beat>>3)%4]
  const hz=i=>440*2**((chord[i]-69)/12)
  if(beat%8===0){
    tone(hz(0)/2,3.6,.19,'triangle',hz(0)/2,0,music)
    tone(hz(3),3,.065,'sine',hz(3),0,music)
  }
  const f=hz([1,2,4,3,5,3,4,2,1,3,2,4,3,2,3,1][beat%16])
  if(fighting||beat%8!==7)tone(f,1.45,.115,'triangle',f,0,music)
  if(fighting&&beat%2===0)tone(102,.25,.22,'sine',42,0,music)
  clock=audio.currentTime+(fighting?.245:.395)
  beat++
}
function chime(notes){notes.forEach((f,i)=>tone(f,.64,.15,'triangle',f,i*.105))}
document.addEventListener('pointerdown',unlock)
document.addEventListener('keydown',unlock)
const icon=k=>'<svg class="icon" aria-hidden="true"><use href="#'+k+'"/></svg>'
const round=(k,label,action=k)=>'<button title="'+label+'" aria-label="'+label+'" class="round '+k+'" data-action="'+action+'">'+icon(k)+'</button>'
const btn=(text,act,primary=false)=>'<button class="big '+(primary?'honey':'')+'" data-action="'+act+'">'+text+'</button>'
const sprite=i=>'<span class="sprite '+(i===12?'worker':i===11?'drop':'')+'" style="--x:'+i%4*100/3+'%;--y:'+Math.floor(i/4)*50+'%"></span>'
const stars=n=>'<span class="stars" aria-label="'+n+' of 3 stars">'+'★'.repeat(n)+'<span class="empty">'+'★'.repeat(3-n)+'</span></span>'
const names=['Scout','Guard','Dart','Bloom','Sunburst','Ant']
const roles=['Fast, low-cost attacker','Armored front line • 2 hive damage','Long-range striker','Heals nearby friends','Scorch foes and heal allies','Collect nectar from a flower']
const deck=[0,1,2,3,5,4]
let game=null,stage,chapter=0,arena=3,difficulty=1,view='',selected=0,running=false,rate=1,hover=-1
let tip='',tipUntil=0,finishAt=0,acc=0,drag=null
const prices=[...insects.slice(0,4).map(i=>i.cost),0,15]
const now=()=>performance.now()/1000
function toolbar(){
  const sound=round(prefs.muted?'mute':'sound',prefs.muted?'Enable sound':'Mute sound','audio')
  $('#tools').innerHTML=sound+round('settings','Settings')+(document.fullscreenEnabled?round('full','Toggle fullscreen'):'')
  $('#controls').innerHTML=sound+(model?round('camera','Toggle close view (C)'):'')+'<button class="round" id="speed" data-action="speed" title="Game speed">'+rate+'×</button>'+round('pause','Pause')
}
toolbar()
for(let i=0;i<52;i++){
  const p=document.createElement('i')
  p.style.cssText='--t:'+(6+Math.random()*11)+'s;--r:'+(1+Math.random()*3)+'px;top:'+Math.random()*106+'%;left:'+Math.random()*100+'%;animation-delay:-'+Math.random()*19+'s'
  $('#dust').append(p)
}
function show(which,title,body,back='close'){
  view=which
  modal.className=which
  modal.innerHTML=(back?round('close','Close',back):'')+'<h2>'+title+'</h2>'+body
  modal.setAttribute('aria-label',title)
  if(!modal.open)modal.showModal()
  modal.scrollTop=0
}
function closeMenu(){modal.close();view=''}
function main(){
  game=null
  closeMenu()
  home.hidden=false
  battle.hidden=true
  toolbar()
}
function settings(){
  show('settings','Settings',['music','effects'].map(k=>'<label class="setting">'+(k==='music'?'Music':'Sound effects')+'<input type="range" data-key="'+k+'" value="'+prefs[k]+'"></label>').join('')+
    '<label class="setting">Reduce motion & flashes<input type="checkbox" data-key="reduce" '+(prefs.reduce?'checked':'')+'></label>'+
    btn('Done',game?'pause':'close',true),game?'pause':'close')
}
modal.oninput=e=>{
  const k=e.target.dataset.key
  if(!k)return
  prefs[k]=k==='reduce'?e.target.checked:+e.target.value
  if(k!=='reduce')prefs.muted=false
  volume();save();toolbar()
}
function guide(){
  const info=['Outrun the enemy. Each Scout that reaches the nest deals 1 damage.','Absorb hits and deal 2 damage to the nest. Send first.','Fire from behind a Guard. Fragile up close.','Restore 22 health to a nearby ally every 1.35 seconds.','Heal your entire path by 55 and hit every enemy there for 74. Recharges in 20 seconds.','Assign one per path. Earn 7 nectar per trip or 14 from a friendly flower.']
  show('guide','Field Guide','<p>Choose a bug and tap a path to send it from the left hive. Bugs fight automatically. Reach the purple nest to damage it.</p>'+
   deck.map(i=>'<div class="guideRow">'+(i===4?icon('sun'):sprite(i===5?12:i))+'<div><b>'+names[i]+'</b> '+info[i]+'</div></div>').join('')+
   '<p class="tips">Cross a daisy to capture it and earn <b>+1 nectar per second</b>. Capture all three for <b>Honey Rush</b>, a 6-second speed and attack boost. Watch for the red arrow marking the next attack. Your hive can take 12 hits.<br><br><b>1–5</b> select a unit · <b>6</b> Sunburst<br><b>Q / W / E</b> top, middle, bottom · <b>Space</b> pause<br><b>C</b> close view · Hold right mouse and drag to orbit</p>'+btn('Got it',game?'pause':'close',true),game?'pause':'close')
}
const coords=[[14,63],[23,33],[39,42],[46,70],[59,53],[77,73],[76,40],[90,24]]
function campaign(){
  chapter=Math.min(chapters.length-1,prefs.stars.length)
  show('campaign','Honeywood Campaign','<div class="atlas"><svg viewBox="0 0 100 100" preserveAspectRatio="none"><polyline points="'+coords.map(c=>c.join(',')).join(' ')+'"/></svg>'+
    coords.map(([x,y],i)=>'<button style="left:'+x+'%;top:'+y+'%" class="round pin" aria-label="'+chapters[i].name+'" data-action="pin'+i+'" '+(i>prefs.stars.length?'disabled':'')+'>'+(i>prefs.stars.length?icon('lock'):i+1)+(prefs.stars[i]?stars(prefs.stars[i]):'')+'</button>').join('')+'</div><div id="brief"></div>')
  preview(chapter)
}
function preview(i){
  chapter=i
  const level=chapters[i]
  document.querySelectorAll('.pin').forEach((el,n)=>el.classList.toggle('current',n===i))
  $('#brief').innerHTML='<div><h3>'+(i+1)+'. '+level.name+'</h3><p>'+level.tip+'</p></div>'+btn('Play','start',true)
}
function skirmishMenu(){
  show('skirmish','Skirmish','<div id="arena"><button class="round" aria-label="Previous arena" data-action="prev">‹</button><button class="round" aria-label="Next arena" data-action="next">›</button></div><h3 id="area" class="sub"></h3><div class="row">'+['Easy','Normal','Hard'].map((s,i)=>'<button class="choice" data-action="diff'+i+'">'+s+'</button>').join('')+'</div><p class="sub" id="rule"></p>'+btn('Start battle','play',true))
  updateArena()
}
function updateArena(){
  $('#arena').style.backgroundImage='url("'+imgs[landscapes[arena]].src+'")'
  $('#area').textContent=areas[arena]
  $('#rule').textContent=difficulty===2?'Stop the Queen and destroy her nest.':'Destroy the enemy nest. Protect your hive.'
  document.querySelectorAll('.choice').forEach((el,i)=>el.classList.toggle('active',i===difficulty))
}
function pause(){
  if(!game||game.result)return
  show('paused','Paused','<p>'+stage.name+' · '+stage.tipIfAny+'</p>'+btn('Resume','close',true)+btn('Field guide','guide')+btn('Settings','settings')+btn('Restart','retry')+btn('Main menu','main'))
}
function results(){
  const win=game.result==='victory',last=chapter===chapters.length-1&&!stage.custom
  const rating=game.hives[0]===12?3:game.hives[0]>=7?2:1
  if(win&&!stage.custom){
    prefs.stars[chapter]=Math.max(prefs.stars[chapter]||0,rating)
    save()
  }
  show('results',win?(last?'Honeywood stands!':'Victory!'):'Defeat',
    '<div class="feature sprite" style="--x:'+(win?'0%':'100%')+';--y:'+(win?'0%':'50%')+'"></div>'+
    (win?'<div>'+stars(rating)+'</div>':'')+'<h3 class="sub">'+stage.name+'</h3><p>'+formatTime(game.time)+' · '+game.kills+' rivals defeated · '+game.hives[0]+'/12 hive health</p>'+
    '<p class="tips">'+(win?(last?'The Thorn Queen has fallen. The forest is yours.':rating===3?'A flawless defense! Your hive is untouched.':'Keep your hive untouched to earn all three stars.'):(stage.rescue?'Send a Guard and Dart together to each captive.':stage.boss?'Stop the Queen before she reaches your hive. Fight behind Guards and use Sunburst.':'Send a Guard first, then a Dart. Work more flowers for extra nectar.'))+'</p>'+
    '<div class="actions">'+(win&&!stage.custom&&!last?btn('Next mission','advance',true):'')+btn(win?'Play again':'Try again','retry',!win||stage.custom||last)+btn(stage.custom?'Skirmish':'Campaign map',stage.custom?'skirmish':'campaign')+btn('Main menu','main')+'</div>',null)
}
function action(a){
  if(a.startsWith('pin'))return preview(+a.slice(3))
  if(a.startsWith('diff')){difficulty=+a.slice(4);return updateArena()}
  switch(a){
    case 'audio':prefs.muted=!prefs.muted;volume();save();toolbar();break
    case 'full':(document.fullscreenElement?document.exitFullscreen():document.documentElement.requestFullscreen()).catch(()=>{});break
    case 'skirmish':main();skirmishMenu();break
    case 'campaign':main();campaign();break
    case 'close':closeMenu();break
    case 'main':main();break
    case 'guide':guide();break
    case 'settings':settings();break
    case 'next':case 'prev':arena=(arena+(a==='next'?1:-1)+areas.length)%areas.length;updateArena();break
    case 'advance':chapter++;start(chapters[chapter]);break
    case 'start':start(chapters[chapter]);break
    case 'play':start(skirmish(arena,difficulty));break
    case 'pause':pause();break
    case 'camera':toggleCamera();break
    case 'speed':rate=rate===1?2:1;$('#speed').textContent=rate+'×';break
    case 'retry':start(stage);break
  }
}
document.addEventListener('click',e=>{
  const el=e.target.closest('[data-action]')
  if(!el||game?.result&&!modal.open)return
  action(el.dataset.action)
  tone(480,.14,.11,'triangle',750)
})
modal.oncancel=e=>{e.preventDefault();if(view!=='results')action(game&&view!=='paused'?'pause':'close')}
document.addEventListener('visibilitychange',()=>{if(document.hidden&&game&&!modal.open)pause()})

let W,H,S,mapH,portrait,shake=0,fx=[],lastSound=0
function fit(){
  W=innerWidth;H=innerHeight
  portrait=W<=H
  mapH=H*(portrait?.822:1)
  S=Math.min(mapH/850,W/(portrait?840:1390))
  const scale=Math.min(devicePixelRatio,2)
  field.width=Math.round(W*scale)
  field.height=Math.round(H*scale)
  ctx.setTransform(scale,0,0,scale,0,0)
  resizeWorld()
}
window.addEventListener('resize',fit)
fit()
function start(s){
  stage={...s,tipIfAny:s.tip||(s.boss?'Defeat the Queen and her nest.':'Destroy the purple nest.')}
  fx=[];shake=0;finishAt=0;hover=-1;drag=null;tipUntil=0
  resetView();rate=1;acc=0;running=false
  game=new Match(stage,eventFX)
  home.hidden=true;battle.hidden=false;closeMenu();toolbar()
  $('#deck').innerHTML=deck.map((i,k)=>'<button class="card" data-bug="'+i+'" aria-label="'+names[i]+', '+roles[i]+'">'+(i===4?icon('sun'):sprite(i===5?12:i))+'<kbd>'+(k+1)+'</kbd><span>'+names[i]+'</span><small>'+(i===4?'Ready':sprite(11)+prices[i])+'</small></button>').join('')
  select(s.harvest?5:0,false)
  chime([294,370,440,587])
  updateHUD()
}
function select(i,explain=true){
  selected=i
  for(const el of $('#deck').children){
    el.classList.toggle('on',+el.dataset.bug===i)
    el.setAttribute('aria-pressed',String(+el.dataset.bug===i))
  }
  if(explain){message(names[i]+' • '+roles[i]+' • Tap a path',2.5);tone(430+i*48,.12)}
}
function message(value,t=2){tip=value;tipUntil=now()+t}
function deploy(lane){
  if(!game||game.result||modal.open||lane<0||inspect)return
  const error=game.deploy(selected,lane)
  if(error){message(error,1.4);tone(159,.17,.14,'triangle',84);return}
  if(selected===4||selected===5&&game.ants.every(Boolean))select(0,false)
  if(!running&&stage.boss)message('Defeat the Queen before she reaches your hive!',4)
  else if(!running)message(stage.harvest?'Assign an Ant to each path, then defend them.':'Cross a daisy to earn more nectar.',4)
  else tipUntil=0
  running=true
}
function pathAt(x,y){
  if(y<mapH*.125||y>mapH*.84)return -1
  if(model){[x,y]=unproject(x,y)}
  const u=(x/W-.13)/.74*1000
  const dist=[0,1,2].map(i=>Math.abs(y-route(i,u)))
  return dist.indexOf(Math.min(...dist))
}
field.onpointermove=e=>hover=pathAt(e.clientX,e.clientY)
field.onpointerleave=()=>hover=-1
field.onpointerdown=e=>{if(e.button===0)deploy(pathAt(e.clientX,e.clientY))}
$('#deck').onpointerdown=e=>{
  const item=e.target.closest('.card')
  if(!item||e.button!==0)return
  select(+item.dataset.bug)
  drag=e.pointerId
  item.setPointerCapture(drag)
}
$('#deck').onclick=e=>{
  if(!e.detail&&e.target.closest('.card'))select(+e.target.closest('.card').dataset.bug)
}
document.addEventListener('pointermove',e=>{if(drag===e.pointerId)hover=pathAt(e.clientX,e.clientY)})
document.addEventListener('pointerup',e=>{
  if(e.pointerType==='touch')hover=-1
  if(e.pointerId===drag){
    drag=null
    if(e.clientY<$('#deck').getBoundingClientRect().top)deploy(pathAt(e.clientX,e.clientY))
    hover=-1
  }
})
document.addEventListener('pointercancel',()=>{drag=null;hover=-1})
document.addEventListener('keydown',e=>{
  if(e.repeat){if(['Enter',' '].includes(e.key))e.preventDefault();return}
  if(!game||game.result||e.ctrlKey||e.metaKey||e.altKey)return
  if(e.key===' '&&(!modal.open||view==='paused')){
    e.preventDefault()
    return modal.open?closeMenu():pause()
  }
  if(modal.open)return
  if(e.key.toLowerCase()==='c')toggleCamera()
  if(e.key==='Escape'){e.preventDefault();pause();return}
  if('123456'.includes(e.key))select(deck[+e.key-1])
  const lane='qwe'.indexOf(e.key.toLowerCase())
  if(lane>=0)deploy(lane)
})
function formatTime(t){
  const sec=Math.max(0,Math.floor(t))
  return Math.floor(sec/60)+':'+String(sec%60).padStart(2,'0')
}
function setText(s,v){const el=$(s);if(el.textContent!==String(v))el.textContent=v}
function updateHUD(){
  const t=game.time,s=stage
  setText('#count',Math.floor(game.nectar))
  setText('#income','+'+game.income+'/s')
  const title=s.harvest?'Harvest '+game.collected+'/'+s.harvest:s.rescue?'Rescue '+(3-game.hives[1])+'/3':s.survive?'Hold the hive':game.queen?'Stop the Queen!':'Destroy the nest'
  setText('#levelName',title)
  setText('#time',(portrait?'':s.name+'  •  ')+formatTime(s.survive||s.rescue?Math.ceil((s.survive||s.rescue)-t):t))
  for(const el of $('#deck').children){
    const i=+el.dataset.bug
    el.classList.toggle('low',prices[i]>game.nectar||i===4&&game.cool>0||i===5&&game.ants.every(Boolean))
    if(i===4)setText('[data-bug="4"] small',game.cool>0?Math.ceil(game.cool)+'s':'Ready')
    if(i===5&&game.ants.every(Boolean))setText('[data-bug="5"] small','Full')
  }
  let hint=''
  if(now()<tipUntil)hint=tip
  else if(!running)hint=s.harvest?'Tap a path to send an Ant for nectar':s.rescue?'Tap a path to reach the captive at its end':s.boss?'Stop the Queen or lose your hive! Tap to deploy.':'Tap a path to send your '+names[selected]
  else if(game.rush)hint='Honey Rush • '+Math.ceil(game.rush)+'s'
  else if(t>6&&t<12&&!s.harvest&&!s.rescue&&!s.boss)hint='Send an Ant for extra nectar on each path.'
  else if(s.harvest&&!game.ants.some(Boolean))hint='Only Ant deliveries count. Choose Ant and tap a path.'
  else if(t>14&&t<19&&!game.cool)hint='Choose Sunburst to heal allies and hit a whole path.'
  setText('#hint',game.result?'':hint)
}
const gold='#ffda51',mint='#77ffc1',purple='#fda0ff'
function eventFX(type,u,v){
  const life={spawn:.42,attack:.17,down:.5,sun:.63,base:.66,heal:.74,beam:.29,delivery:1,flower:.85}
  if(type==='rush'){
    message('Honey Rush! • 50% faster for 6 seconds',3)
    chime([392,494,587,784,988])
    return
  }
  if(type==='end'){
    finishAt=now()+(prefs.reduce?.6:1.25)
    if(model&&!prefs.reduce){
      const target=u==='victory'?(stage.rescue||stage.harvest||stage.survive?.5:.86):.14
      resetView()
      focus={x:W*target,y:mapH*.48,ending:now()}
    }
    chime(u==='victory'?[330,415,494,659,830]:[349,311,262,196])
    return
  }
  const o={type,x:u.x??500,lane:u.lane,team:u.team,age:0,duration:life[type],color:u.team===1?mint:purple}
  if(type==='spawn'&&u.team===1){
    tone(280,.19,.1,'triangle',590)
    if(!game?.sent||game.sent%5===3)o.label=['Buzz ahead!','Shells up!','Eyes sharp!','Stay close!'][u.id]||'Lunch time!'
  }
  if(type==='spawn'&&o.label)o.duration=.92
  if(type==='delivery'){o.label='+'+v;o.color=gold;tone(919,.26,.075)}
  if(type==='base'){
    shake=.58
    o.label=u.team===1?(stage.rescue?'Free!':stage.harvest||stage.survive?'+5':'−'+u.power):'−'+u.power
    tone(145,.45,.27,'triangle',40)
  }
  if(type==='attack'||type==='beam'){
    o.to=v.x
    if(type==='attack'&&now()-lastSound>.09){
      tone(u.reach>100?610:180,.105,.069,'triangle',80)
      lastSound=now()
    }
  }
  if(type==='sun'){shake=.81;chime([294,440,587,880]);tone(90,.55,.25,'triangle',35)}
  if(type==='heal')o.label='+'+v
  if(type==='down')tone(230,.18,.083,'sine',44)
  if(type==='flower'){
    o.label=u.team===1?'+1/s':'Lost!'
    if(u.team===1)chime([587,784])
  }
  fx.push(o)
}
function pos(x){return W*(.13+.74*x/1000)}
function route(lane,x){
  if(stage.map===5){
    const f=.5+(.74*x/1000-.37)*Math.min(1,W/(mapH*1.4))
    return mapH*([.247,.47,.70][lane]+Math.sin(f*14+[.74,-.45,-.98][lane])*(lane?.043:.03)+(portrait?.046:0))
  }
  const bend=Math.sin(x*.009+lane*2)*.015*(stage.map>=3?1:.65)
  return mapH*((stage.map===3?[.22,.466,.744]:[.25,.48,.72])[lane]+bend+(portrait?.046:0))
}
function path(lane,color,width,dash=[]){
  ctx.beginPath()
  for(let x=-50;x<1060;x+=12){const point=[pos(x),route(lane,x)];ctx.lineTo(...(model?project(...point):point))}
  ctx.strokeStyle=color;ctx.lineWidth=width;ctx.lineCap='round';ctx.setLineDash(dash);ctx.stroke();ctx.setLineDash([])
}
function circle(x,y,r,c,stroke=0,ry=r){
  ctx.beginPath();ctx.ellipse(x,y,r,ry,0,0,Math.PI*2)
  if(stroke){ctx.strokeStyle=c;ctx.lineWidth=stroke;ctx.stroke()}
  else{ctx.fillStyle=c;ctx.fill()}
}
function label(str,x,y,size,color='#fff3cf'){
  ctx.textAlign='center';ctx.textBaseline='middle';ctx.font=size+'px Lilita, sans-serif'
  ctx.lineWidth=Math.max(2,size*.17);ctx.strokeStyle='#28170ff0';ctx.lineJoin='round'
  ctx.strokeText(str,x,y);ctx.fillStyle=color;ctx.fillText(str,x,y)
}
function art(i,x,y,size,dir=1,angle=0){
  const img=i===12?imgs.worker:imgs.units
  if(!img.naturalWidth)return
  ctx.save();ctx.translate(x,y);ctx.rotate(angle);ctx.scale(dir,1)
  if(i===12)ctx.drawImage(img,-size/2,-size/2,size,size)
  else{
    const box=img.naturalWidth/4
    ctx.drawImage(img,i%4*box+2,Math.floor(i/4)*box+2,box-4,box-4,-size/2,-size/2,size,size)
  }
  ctx.restore()
}
function bar(x,y,w,h,part,color){
  ctx.fillStyle='#291710'
  ctx.beginPath();ctx.roundRect(x-w/2-2,y-2,w+4,h+4,h);ctx.fill()
  if(part>0){
    ctx.fillStyle=color
    ctx.beginPath();ctx.roundRect(x-w/2,y,part*w,h,h/2);ctx.fill()
    ctx.fillStyle='#ffffff65';ctx.fillRect(x-w/2+1,y+1,Math.max(0,part*w-2),h/4)
  }
}
function bases(t){
  for(let side=0;side<2;side++){
    if(side&&stage.rescue)continue
    const x=W*(side?.932:.068),y=route(1,side*1000),w=Math.min(.137*W,175*S),hp=game.hives[side]
    const free=side&&(stage.harvest||stage.survive)
    circle(x,y+w*.35,w*.49,'#23100677',0,w*.17)
    art(8+side,x,y,w,side?-1:1)
    if(!free){
      bar(x,y-w*.55,w*.79,9*S,hp/(side?stage.hp:12),side?'#ff6664':'#8ee856')
      label(hp+'/'+(side?stage.hp:12),x,y-w*.55-15*S,Math.max(12,22*S))
    }
    if(!side&&hp<=4)circle(x,y,w*.48,'rgba(255,45,23,'+(.5+.35*Math.sin(t*6))+')',4*S)
  }
}
function terrain(t){
  const bg=imgs[landscapes[stage.map]]
  if(bg.naturalWidth){const w=Math.max(W,mapH*1.48);ctx.drawImage(bg,(W-w)/2,portrait?mapH*.044:0,w,mapH)}
  const grad=ctx.createLinearGradient(0,0,0,H)
  grad.addColorStop(0,'#031912d6');grad.addColorStop(.19,'#03191200');grad.addColorStop(portrait?.6:.73,'#03191200');grad.addColorStop(1,'#031912ee')
  ctx.fillStyle=grad;ctx.fillRect(0,0,W,H)
  for(let i=0;i<3;i++){
    const hot=i===hover
    if(hot)path(i,selected===4?'#ffe34a72':'#ffef9e44',85*S)
    if(hot||!running)path(i,'#fff8c697',4*S,[6*S,16*S])
    const y=route(i,500),owner=game.flowers[i]
    const x=W/2,r=S*46,c=owner===1?mint:owner===-1?purple:'#ffedab'
    circle(x,y,r*1.03,'#24150488')
    circle(x,y,r*1.02,c,4*S)
    art(10,x,y,r*1.88,1,Math.sin(t*.95+i)*.09)
    if(owner)label(owner===1?'+1':'×',x,y+r,S*23,c)
    const X=pos(35),Y=route(i,35)
    if(!running||hot){
      circle(X,Y,25*S,'#1b2c19be');circle(X,Y,25*S,gold,2*S)
      label(portrait?'›':'QWE'[i],X,Y,Math.max(15,27*S))
    }
    if(stage.rescue&&!game.freed[i]){
      circle(pos(1030),route(i,1030),48*S,'#90f6ff',4*S)
      art(3,pos(1030),route(i,1030),80*S,-1)
    }
  }
  bases(t)
  arrow(pos(944),route(game.lane,944)-44*S)
}
function creatures(t){
  for(const a of game.ants){
    if(!a)continue
    const x=pos(a.x),y=route(a.lane,a.x)+44*S
    circle(x,y+21*S,24*S,'#26150455',0,8*S)
    art(12,x,y,53*S,a.load?-1:1,Math.sin(19*t)*.07)
    if(a.load)art(11,x+13*S,y-24*S,28*S)
  }
  for(const u of game.units){
    const x=pos(u.x),w=S*u.size,ground=u.id===1||u.id===5
    const track=route(u.lane,u.x)+Math.sin(u.serial*23)*12*S
    const y=track+(ground?Math.sin(t*17)*S*2:(Math.sin(t*6+u.serial)*5-11)*S)
    const lunge=prefs.reduce?0:Math.sin(u.lunge/.23*Math.PI)
    circle(x,track+w*.37,w*.37,'#31160959',0,w*.105)
    if(u.flash>0&&!prefs.reduce)circle(x,y,w*.43,'#fff2b468')
    art(u.id,x+u.team*lunge*w*.17,y,w,u.team,lunge*.12*u.team)
    if(u.life<u.hp||u.id===7)bar(x,y-w*.55,w*.66,Math.max(3,6*S),u.life/u.hp,u.team===1?'#94ee57':'#ff6262')
  }
}

function visuals(t){
  for(const o of fx){
    const f=o.age/o.duration
    const visualPos=(v)=>model?project(pos(v),route(o.lane,v),36*S):[pos(v),route(o.lane,v)]
    let [x,y]=visualPos(o.x)
    ctx.globalAlpha=Math.min(1,(1-f)*2)
    if(o.type==='sun'){
      path(o.lane,'#ffbc1d88',135*S)
      if(!prefs.reduce){
        path(o.lane,'#fffaccb0',40*S)
        ;[x,y]=visualPos(1050*f)
        circle(x,y,65*S,'#ffef99')
      }
    }
    if(o.to!==undefined){
      const [target,endY]=visualPos(o.to)
      if(o.type==='beam'||Math.abs(target-x)>W*.08){
        ctx.beginPath();ctx.moveTo(x,y);ctx.lineTo(target,endY)
        ctx.strokeStyle=o.type==='beam'?'#a7ff6e':o.color;ctx.lineWidth=5*S;ctx.stroke()
      }
      x=target;y=endY
    }
    if(o.type==='flower'||o.type==='spawn'||o.type==='base')circle(x,y,S*(20+f*64),o.color,S*5)
    if(!prefs.reduce&&['attack','base','down','sun'].includes(o.type)){
      const radius=S*(o.type==='attack'?31:76)
      for(let j=0;j<11;j++){
        const a=j*2.4
        circle(x+Math.sin(a)*radius*f,y+Math.cos(a)*radius*f,Math.max(1,5*S*(1-f)),j%2?gold:'#fffcca')
      }
    }
    if(o.label)label(o.label,x,y-(56+f*34)*S,Math.max(13,25*S),o.color)
    ctx.globalAlpha=1
  }
  if(!prefs.reduce)for(let i=0;i<44;i++){
    const x=(i*473+t*8)%W,y=(i*227-t*10+100*H)%H
    ctx.globalAlpha=.36+.32*Math.sin(t*2+i)
    circle(x,y,2.6*S,'#fff597')
    circle(x,y,6*S,'#ffe0444a')
  }
  ctx.globalAlpha=1
}
function render(){
  const t=prefs.reduce?0:game.time
  if(model){renderWorld(t);return}
  ctx.save()
  ctx.fillStyle='#082820';ctx.fillRect(0,0,W,H)
  if(shake&&!prefs.reduce)ctx.translate(shake**2*Math.sin(now()*90)*9*S,shake**2*Math.cos(now()*100)*8*S)
  terrain(t)
  creatures(t)
  visuals(t)
  ctx.restore()
}
let last=performance.now()
function frame(timestamp){
  const dt=Math.max(0,Math.min(.32,(timestamp-last)/1000))
  last=timestamp
  score()
  if(game&&!modal.open){
    if(running&&!game.result){
      acc+=dt*rate
      while(acc>=STEP){game.step();acc-=STEP}
    }
    for(const o of fx)o.age+=dt
    fx=fx.filter(o=>o.age<o.duration)
    shake=Math.max(0,shake-2.2*dt)
    updateHUD()
    render()
    if(game.result&&now()>=finishAt)results()
  }
  requestAnimationFrame(frame)
}
requestAnimationFrame(frame)
