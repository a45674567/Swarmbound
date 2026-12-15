'use strict'
// Tactical coordinates are projected onto the XZ ground plane. The camera can
// change elevation and orbit without changing any route in the simulation.
const canvas3d=document.getElementById('world')
const T=window.THREE
let model=null,scene,cam,ground,groundTex,light,fill,rig,point,caster
const batches={},textures={},baseAngle=.94,tilt=Math.sin(baseAngle)
let renderBudget=1950
let focus=null,inspect=null,zoom=1,yaw=0,elevation=baseAngle
function batch(name,geo,mat,count){
  const mesh=new T.InstancedMesh(geo,mat,count)
  mesh.frustumCulled=false
  mesh.instanceMatrix.setUsage(T.DynamicDrawUsage)
  scene.add(mesh)
  batches[name]=mesh
}
function init3d(){
  const gl=canvas3d.getContext('webgl2',{antialias:true,alpha:false})
  if(!T||!gl)return
  const debug=gl.getExtension('WEBGL_debug_renderer_info')
  if(debug&&/swiftshader|llvmpipe/i.test(gl.getParameter(debug.UNMASKED_RENDERER_WEBGL)))renderBudget=980
  model=new T.WebGLRenderer({canvas:canvas3d,context:gl,antialias:true})
  scene=new T.Scene()
  cam=new T.OrthographicCamera(-1,1,1,-1,.1,50000)
  rig=new T.Object3D()
  point=new T.Vector3()
  caster=new T.Raycaster()
  fill=new T.HemisphereLight(0xfff4eb,0xf6be91,1.52)
  light=new T.DirectionalLight(0xffedd1,2.28)
  light.position.set(-4,6,3)
  const rim=new T.DirectionalLight(0xfff2d3,1.82)
  rim.position.set(1,2,-4)
  scene.add(fill,light,rim)
  ground=new T.Mesh(new T.PlaneGeometry(1,1),new T.MeshBasicMaterial())
  ground.rotation.x=-Math.PI/2
  scene.add(ground)
  const shell=new T.MeshPhongMaterial({shininess:36,specular:0x38302f})
  batch('body',new T.SphereGeometry(1,16,12),shell,1350)
  batch('dot',new T.SphereGeometry(1,8,6),shell,2400)
  batch('thorn',new T.ConeGeometry(1,2,9),shell,400)
  batch('ring',new T.TorusGeometry(1,.07,6,42),new T.MeshBasicMaterial(),16)
  batch('wings',new T.SphereGeometry(1,12,6),new T.MeshPhongMaterial({transparent:true,opacity:.76,depthWrite:false,specular:0xffffff,shininess:58}),260)
  const c=document.createElement('canvas')
  c.width=c.height=64
  const brush=c.getContext('2d'),fade=brush.createRadialGradient(32,32,0,32,32,32)
  fade.addColorStop(0,'#ffffffea');fade.addColorStop(.56,'#ffffff97');fade.addColorStop(1,'#ffffff00')
  brush.fillStyle=fade;brush.fillRect(0,0,64,64)
  batch('shade',new T.PlaneGeometry(2,2),new T.MeshBasicMaterial({map:new T.CanvasTexture(c),transparent:true,opacity:.71,depthWrite:false}),200)
  batches.shade.renderOrder=-3
}
init3d()
function resizeWorld(){
  if(!model)return
  model.setPixelRatio(Math.min(devicePixelRatio,1.6,renderBudget/W))
  model.setSize(W,H,false)
  Object.assign(cam,{left:-W/2,right:W/2,top:H/2,bottom:-H/2})
  resetView()
}
function resetView(){
  focus=inspect=null
  yaw=0;zoom=1;elevation=baseAngle
  document.querySelector('.camera')?.classList.remove('on')
}
function toggleCamera(){
  if(!model)return
  if(focus){resetView();return}
  const unit=game.units.reduce((a,b)=>!a||Math.abs(b.x-500)<Math.abs(a.x-500)?b:a,null)
  focus={x:unit?pos(unit.x):W*.5,y:unit?route(unit.lane,unit.x):mapH*.48,unit}
  zoom=portrait?1.65:2.35;elevation=.56
  document.querySelector('.camera')?.classList.add('on')
  message('Close view • Tap the camera to reset',1.8)
}
const controls=document.getElementById('field')
controls.oncontextmenu=e=>e.preventDefault()
controls.addEventListener('pointerdown',e=>{
  if(!model||game?.result||e.button!==2)return
  e.preventDefault()
  const [x,y]=unproject(e.clientX,e.clientY)
  inspect={x:e.clientX,y:e.clientY,id:e.pointerId}
  controls.setPointerCapture(e.pointerId)
  focus={x,y};zoom=2.35;elevation=.57
  document.querySelector('.camera')?.classList.add('on')
})
controls.addEventListener('pointermove',e=>{
  if(!inspect)return
  yaw=Math.max(-1.3,Math.min(1.3,(e.clientX-inspect.x)*.006))
  elevation=Math.max(.38,Math.min(1.3,.57+(e.clientY-inspect.y)*.005))
})
controls.addEventListener('lostpointercapture',e=>{if(e.pointerId===inspect?.id)resetView()})
controls.addEventListener('wheel',e=>{
  if(!model||!game||game.result||modal.open)return
  e.preventDefault()
  const [x,y]=unproject(e.clientX,e.clientY)
  zoom=Math.max(1,Math.min(3.2,zoom*Math.exp(-e.deltaY*.002)))
  if(zoom===1)return resetView()
  focus={x,y}
  elevation=.94-.16*(zoom-1)
  document.querySelector('.camera')?.classList.add('on')
},{passive:false})
function project(x,y,h=0){
  point.set(x,h,y/tilt).project(cam)
  return [(point.x+1)*W/2,(1-point.y)*H/2]
}
function unproject(x,y){
  caster.setFromCamera({x:x/W*2-1,y:1-2*y/H},cam)
  const r=caster.ray
  r.at(-r.origin.y/r.direction.y,point)
  return [point.x,point.z*tilt]
}
function camera(){
  if(focus?.unit){
    if(focus.unit.life<=0)focus.unit=game.units.find(u=>u.lane===focus.unit.lane)
    if(focus.unit){
      focus.x=pos(focus.unit.x)
      focus.y=route(focus.unit.lane,focus.unit.x)
    }
  }
  const jitter=prefs.reduce?0:S*shake**2*8
  const ease=focus?.ending?1-Math.pow(1-Math.min(1,(now()-focus.ending)/1.12),3):1
  if(focus?.ending){
    zoom=1+ease*.72
    elevation=baseAngle-ease*.28
  }
  const x=W*.5+((focus?.x??W*.5)-W*.5)*ease+Math.sin(now()*89)*jitter
  const z=(H*.5+((focus?.y??H*.5)-H*.5)*ease+Math.cos(now()*106)*jitter)/tilt
  const h=focus?40*S*ease:0
  cam.zoom=zoom
  cam.position.set(x+Math.sin(yaw)*Math.cos(elevation)*6000,h+Math.sin(elevation)*6000,z+Math.cos(yaw)*Math.cos(elevation)*6000)
  cam.lookAt(x,h,z)
  cam.updateProjectionMatrix()
  cam.updateMatrixWorld()
}
const palette={}
function put(kind,c,x,y,z,w,h,d,rx=0,ry=0,rz=0){
  const b=batches[kind]
  if(b.count>=b.instanceMatrix.count)return
  rig.position.set(x,y,z)
  rig.scale.set(w,h,d)
  rig.rotation.set(rx,ry,rz,'YXZ')
  rig.updateMatrix()
  b.setMatrixAt(b.count,rig.matrix)
  b.setColorAt(b.count,palette[c]??=new T.Color(c))
  b.count++
}
function shadow(x,y,r){
  put('shade',0x260d12,x+r*.15,.6,y/tilt+r*.13,r*1.34,r*.89,1,-Math.PI/2)
}
// Ellipsoids and tapered parts share instance buffers across the entire swarm.
function local(x,y,size,dir,lift){
  const s=size/100
  return (c,a,b,d,w,h,r,rz=0,rx=0,ry=0,kind='body')=>{
    put(kind,c,x+dir*a*s,lift+b*s,y/tilt+d*s,w*s,h*s,r*s,rx,dir*ry,dir*rz)
  }
}
function bug(id,x,y,w,dir,t,hit=0,flash=false,load=0){
  const ant=id===12,fly=![1,5,12].includes(id),queen=id===7,bee=id===0||id===4||queen
  const main=flash?0xffebcf:ant?0xe66b18:[0xffb513,0xe52016,0x0bafc8,0xe64c8e,0xff7710,0x7037a9,0xb92e37,0x602594][id]
  const dark=0x271729,eye=0x120e20,cream=0xffe4ad
  const lift=fly?w*(.21+.044*Math.sin(t*8)):0
  shadow(x,y,w*.47)
  const part=local(x+dir*hit*w*.17,y,w,dir,lift)
  const dot=(...args)=>{while(args.length<10)args.push(0);part(...args,'dot')}
  const tick=fly?0:Math.sin(t*18)*1.8
  for(const side of [-1,1]){
    for(let i=0;i<3;i++){
      const gait=Math.sin(t*18+i*Math.PI+(side===1?0:Math.PI))
      const knee=fly?17:16+Math.max(0,gait*5)
      const a=(i-1)*15-5
      dot(dark,a,22,side*13,3,9,3,.28*(i-1),side*-.9)
      dot(dark,a+gait*3,knee-5,side*21,2.7,10,2.7,-.35*gait,side*-.37)
      dot(dark,a+gait*5+2,knee-13,side*24,5.6,3,3.6)
    }
  }
  part(dark,-7,29+tick,0,23,19,19)
  if(bee){
    for(let i=0;i<5;i++){
      const r=[12,17,20,20,17][i]
      part(i%2?dark:main,-39+i*7,30+tick,0,11,r,r)
    }
    part(dark,-49,30,0,4,9,4,Math.PI/2,0,0,'thorn')
    if(!id){
      part(0xea2112,10,32,0,11,23,23)
      part(0xf12b1c,-19,41,14,33,3,7,-.14+Math.sin(t*10)*.09)
    }
  }else if(id===1||id===5){
    part(main,-11,34+tick,0,36,29,31)
    part(dark,-14,59+tick,0,29,4,1.7)
    for(const j of [-1,1]){
      for(let i=0;i<3;i++)dot(id===1?dark:0xa170d1,-30+i*18,51+tick+(i===1?3:0),j*17,6,5,6)
      if(id===5)part(0xb987ee,-22,58,j*14,6,14,6,.45,j*.31,0,'thorn')
    }
  }else if(id===2||id===6){
    for(let i=0;i<6;i++)dot(i%2?main:dark,-17-i*8,32+i*1.6,0,8,9-i,9-i)
  }else part(main,-30,31,0,20,16,17)
  const face=id===1?cream:queen||id===4||id===6?dark:main
  part(face,24,38+tick,0,26,25,25)
  for(const j of [-1,1]){
    const evil=id>=4&&!ant
    part(evil?0xff5264:eye,40,43+tick,j*15,9,12,9)
    dot(0xffffff,44,49+tick,j*18,3.6,3.6,3.6)
    dot(dark,38,54+tick,j*15,9,2,3,evil?-.5:-.17)
    dot(dark,23,67+tick,j*12,1.9,12,1.9,-.31,j*.43)
    dot(dark,26,77+tick,j*16,3,3,3)
    if(fly){
      const flap=.55+.39*Math.sin(t*31)
      if(id===3){
        part(0xf35eab,-8,55,j*26,24,34,7,.28,j*flap)
        part(0xffaed5,-33,45,j*25,18,24,8,.6,j*flap)
        dot(0xffeadc,-8,68,j*(25+flap*14),8,7,8)
      }else for(let i=0;i<2;i++){
        const len=23+i*10
        part(id===6?0xf9b2ca:0xb6efff,-11-i*9,48+flap*14,j*(17+i*8),len,3.5,11+i*2,-.35,j*flap,j*(.83-i*.52),'wings')
      }
    }
  }
  if(bee&&!queen){
    part(id===0?0xffb80a:0x62284a,48,35,0,4,3,6)
  }
  if(id===1||ant){
    const c=ant?0x78b629:0xa2b4c5
    part(c,18,56+tick,0,26,13,26)
    part(c,34,56+tick,0,17,3,21)
    if(!ant)part(0xe72828,10,66+tick,0,18,8,6,-.31)
    if(load)part(0xffb411,-29,57,0,15,17,15)
  }
  if(id===5||id===6)part(id===5?0xe3c8ff:dark,49,39,0,6,20,6,id===5?-.57:-1.7,0,0,'thorn')
  if(queen){
    part(0xffb41a,20,61,0,20,7,21)
    for(let i=0;i<6;i++)part(0xffcf32,20+15*Math.cos(i*1.047),72,15*Math.sin(i*1.047),7,13,7,0,0,0,'thorn')
  }
}
function hive(side,x,y,w){
  const part=local(x,y,w,side?-1:1,0)
  shadow(x,y,w*.65)
  const colors=side?[0x56206e,0x783495]:[0xe78310,0xffbd20]
  for(let i=0;i<6;i++){
    const r=[48,51,48,42,34,22][i]
    part(colors[i%2],0,11+i*13,0,r,16,r)
  }
  for(let i=0;i<11;i++){
    const a=i*2*Math.PI/11
    if(side)part(0xb96dcf,34*Math.cos(a),50,34*Math.sin(a),8,21,8,0,.75,a,'thorn')
    else part(i%2?0x609d28:0x93c623,42*Math.cos(a),6,42*Math.sin(a),22,5,11,.19,0,-a)
  }
  for(let i=0;i<6;i++){
    const a=i*Math.PI/3
    if(side)part(0xba83d9,24*Math.cos(a),76,24*Math.sin(a),6,19,6,0,.5,a,'thorn')
    else part(i%2?0x90c630:0x508416,17*Math.cos(a),79,17*Math.sin(a),18,4,8,.33,0,-a)
  }
  part(side?0xd53368:0xc15e06,21,27,39,20,26,14,0,0,.5)
  part(0x241120,24,26,44,16,21,13,0,0,.5)
  part(side?0xff3857:0xffcb52,26,17,51,13,6,11)
}
function daisy(x,y,owner,t){
  const part=local(x,y,90*S,1,0)
  shadow(x,y,49*S)
  for(let i=0;i<13;i++){
    const a=i*Math.PI*2/13+t*.08
    part(i%2?0xfff4d9:0xffffff,30*Math.cos(a),12,30*Math.sin(a),21,5,8,.17,0,-a)
  }
  part(owner===1?0x77dd4c:owner===-1?0xa047ed:0xffac08,0,17,0,20,12,20)
  part(owner===1?0x85ff91:owner===-1?0xe577ff:0xffdc86,0,3,0,53,53,53,0,Math.PI/2,0,'ring')
}

function board(){
  const key=landscapes[stage.map],night=key==='night'||key==='pond'
  if(!imgs[key].naturalWidth)return
  if(!textures[key]){
    const tex=textures[key]=new T.Texture(imgs[key])
    tex.wrapS=tex.wrapT=T.MirroredRepeatWrapping
    tex.repeat.set(5,5);tex.offset.set(-2,-2)
    tex.colorSpace=T.SRGBColorSpace
    tex.needsUpdate=true
  }
  if(groundTex!==key){
    groundTex=key
    ground.material.map=textures[key]
    ground.material.needsUpdate=true
    light.color.set(night?0xcfdeff:0xffecd2)
    fill.color.set(night?0xb9ceff:0xfff1df)
  }
  ground.scale.set(5*Math.max(W,mapH*1.4),5*mapH/tilt,1)
  ground.position.set(W/2,0,mapH*(portrait?.544:.5)/tilt)
  // Seeded foliage between the routes, with taller leaves towards the borders.
  for(let i=0;i<30;i++){
    const x=((i*.618)%1)*W
    const row=i%4
    const y=([.09,.35,.603,.86][row]+Math.sin(i*97)*.018+(portrait?.046:0))*mapH
    const size=S*(i%3+2)*(row===1||row===2?9:17)
    shadow(x,y,size*.67)
    const part=local(x,y,size,1,0)
    for(let j=-2;j<=2;j++){
      part(night?j%2?0x23788a:0x17606b:stage.map===1||stage.map===4?j%2?0xd47921:0x9d4921:j%2?0x97bb28:0x62911a,
        j*13,20,Math.sin(j*4)*12,10,33,5,-j*.52,.2,j*.8,'dot')
    }
    if((stage.map===4||night)&&i%3===1){
      part(0xffdeb0,0,30,0,11,33,11)
      part(night?0x678aff:0xf0441d,0,56,0,36,20,34)
      for(let j=0;j<4;j++)part(0xfff6e8,20*Math.cos(j*1.57),72,20*Math.sin(j*1.57),5,4,5,0,0,0,'dot')
    }
  }
}
function arrow(x,y){
  const r=Math.max(9,14*S)
  ctx.beginPath();ctx.moveTo(x-r,y);ctx.lineTo(x+r,y-r*.8);ctx.lineTo(x+r*.65,y);ctx.lineTo(x+r,y+r*.8);ctx.closePath()
  ctx.fillStyle='#ff4839';ctx.fill();ctx.strokeStyle='#fff2ab';ctx.lineWidth=2;ctx.stroke()
}
function renderWorld(t){
  camera()
  for(const b of Object.values(batches))b.count=0
  board()
  ctx.clearRect(0,0,W,H)
  const grad=ctx.createLinearGradient(0,0,0,H)
  grad.addColorStop(0,'#02171dde');grad.addColorStop(.17,'#06151100');grad.addColorStop(.72,'#06151100');grad.addColorStop(1,'#071610df')
  ctx.fillStyle=grad;ctx.fillRect(0,0,W,H)
  for(let side=0;side<2;side++){
    if(side&&stage.rescue)continue
    const x=W*(side?.932:.068),y=route(1,side*1000)+24*S,w=Math.min(.121*W,157*S)
    hive(side,x,y,w)
    if(side&&(stage.harvest||stage.survive))continue
    const hp=game.hives[side],max=side?stage.hp:12
    const [a,b]=project(x,y,w*.86)
    const top=b-w*.22*zoom
    bar(a,top,w*.88*zoom,Math.max(4,9*S),hp/max,side?'#ff6866':'#94ef58')
    label(hp+'/'+max,a,top-Math.max(10,16*S),Math.max(12,22*S))
  }
  for(let i=0;i<3;i++){
    const own=game.flowers[i],y=route(i,500)
    daisy(W/2,y,own,t)
    const hot=i===hover&&!inspect
    if(hot)path(i,selected===4?'#ffe34a54':'#fff5a625',82*S*zoom)
    if(hot||!running)path(i,'#fff8c6a3',4*S,[6*S,16*S])
    if(game.rush){
      const [a,b]=project(W/2,y,18*S)
      ctx.save()
      ctx.globalCompositeOperation='lighter'
      const radius=(62+6*Math.sin(t*5))*zoom*S
      const glow=ctx.createRadialGradient(a,b,0,a,b,radius)
      glow.addColorStop(0,'#fff3ab71');glow.addColorStop(1,'#ffd11b00')
      circle(a,b,radius,glow)
      for(let j=0;j<12;j++){
        const r=radius*(.6+.23*Math.sin(t*3+j))
        circle(a+Math.sin(t+j*2.4)*r,b+Math.cos(t+j*2.4)*r,3*S,'#fff8a5')
      }
      ctx.restore()
    }
    if(own){
      const [a,b]=project(W/2,y+38*S)
      label(own===1?'+1':'×',a,b,Math.max(13,21*S),own===1?mint:purple)
    }
    if(!running||hot){
      const [a,b]=project(pos(45),route(i,45))
      circle(a,b,24*S,'#102717bf');circle(a,b,24*S,gold,2*S)
      label(portrait?'›':'QWE'[i],a,b,Math.max(14,26*S))
    }
    if(stage.rescue&&!game.freed[i]){
      const rx=pos(1030),ry=route(i,1030)
      bug(3,rx,ry,80*S,-1,t)
      const [a,b]=project(rx,ry,52*S)
      circle(a,b,48*S*zoom,'#9aefff',3*S)
    }
  }
  arrow(...project(pos(936),route(game.lane,936)-60*S))
  for(const a of game.ants)if(a)bug(12,pos(a.x),route(a.lane,a.x)+52*S,55*S,a.load?-1:1,t,0,false,a.load)
  for(const u of game.units){
    const x=pos(u.x),y=route(u.lane,u.x)+(Math.sin(u.serial*23)*13+22)*S,w=u.size*S
    const lunge=prefs.reduce?0:Math.sin(u.lunge/.23*Math.PI)
    bug(u.id,x,y,w,u.team,t+u.serial,lunge,!prefs.reduce&&u.flash>.04)
    if(u.life<u.hp||u.id===7){
      const [a,b]=project(x,y,w*(u.id===1||u.id===5?.86:1.16))
      bar(a,b-w*.17*zoom,w*.65*zoom,Math.max(3,6*S),u.life/u.hp,u.team===1?'#94ee57':'#ff6262')
    }
  }
  for(const b of Object.values(batches)){
    b.instanceMatrix.needsUpdate=true
    if(b.instanceColor)b.instanceColor.needsUpdate=true
  }
  model.render(scene,cam)
  visuals(t)
}
