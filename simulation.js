// All positions are in route units. Rendering, input, and audio are independent of the fixed-step simulation.
const insects = [
  // name, vitality, strike, movement, reach, attack period, hive damage, nectar, size
  ['Scout', 58,15,101,62,.72,1,15,87],
  ['Guard', 187,13,57,74,.95,2,30,102],
  ['Dart', 43,17,76,228,.88,1,25,97],
  ['Bloom', 54,7,74,155,1.1,1,25,91],
  ['Hornet',53,13,90,60,.76,1,0,88],
  ['Rhino',158,16,48,77,1.12,2,0,108],
  ['Needle',42,13,70,196,.88,1,0,94],
  ['Queen',425,23,38,104,1,5,0,134]
].map(([name,hp,dmg,speed,reach,period,power,cost,size],id)=>({id,name,hp,dmg,speed,reach,period,power,cost,size}))
const landscapes = ['meadow','fall','night','garden','grove','pond']
const areas = ['Sunleaf Meadow','Amber Grove','Moonlit Hollow','Daisy Dell','Toadstool Trail','Lily Lake']
const chapters = [
  {name:'First Flight',map:3,tip:'Break through the hornets.',hp:6,rate:4.1,order:[4,4,4,4,5]},
  {name:'Nectar Run',map:0,tip:'Gather 120 nectar with worker ants.',hp:10,rate:3.6,order:[4,4,5,4],harvest:120},
  {name:'Shell Brigade',map:4,tip:'Use Darts against armored Rhinos.',hp:8,rate:3.45,order:[5,4,4,5,4]},
  {name:'Free the Blooms',map:1,tip:'Reach all three butterflies in 75 seconds.',hp:3,rate:3.5,order:[5,4,6],rescue:75},
  {name:'The Stampede',map:4,tip:'Stop the double waves.',hp:10,rate:3.05,order:[5,6,4,4,5,4],double:4},
  {name:'Night Watch',map:5,tip:'Defend your hive for 75 seconds.',hp:14,rate:2.85,order:[6,4,5,4,6],survive:75},
  {name:'Last Light',map:2,tip:'Take back the occupied flowers.',hp:12,rate:2.6,order:[6,4,5,4,5,6],occupied:true,double:6},
  {name:'Thorn Queen',map:2,tip:'Defeat the Queen and her nest.',hp:12,rate:2.65,order:[5,4,6,4,5,6,4],boss:true,double:5}
]
function skirmish(map,difficulty) {
  return {name:areas[map],map,rate:[3.9,2.95,2.35][difficulty],hp:[7,10,13][difficulty],
    order:[4,5,4,6,4,5],double:[0,6,4][difficulty],boss:difficulty===2,custom:true,difficulty}
}
const STEP = 1/60
class Match {
  constructor(stage,emit=()=>{},random=Math.random){
    this.stage=stage
    this.emit=emit
    this.random=random
    this.time=0
    this.next=2.5
    this.turn=0
    this.lane=1
    this.serial=0
    this.hives=[12,stage.hp]
    this.nectar=65
    this.cool=0
    this.flowers=stage.occupied?[-1,-1,-1]:[0,0,0]
    this.units=[]
    this.kills=0
    this.sent=0
    this.rush=0
    this.rushCooldown=0
    this.ants=[null,null,null]
    this.freed=[false,false,false]
    this.collected=0
    this.result=''
    this.queen=!!stage.boss
    if(stage.rescue){
      for(let i=0;i<3;i++)Object.assign(this.spawn(5,i),{x:805,speed:0})
    }else this.spawn(stage.boss?7:4,1)
  }
  get income(){return 3+this.flowers.filter(v=>v===1).length}
  spawn(id,lane){
    const s=insects[id],team=id<4?1:-1
    const u={...s,serial:this.serial++,lane,team,x:team===1?0:1000,life:s.hp,wait:0,heal:0,flash:0,lunge:0}
    this.units.push(u)
    this.emit('spawn',u)
    return u
  }
  deploy(id,lane){
    if(this.result||lane<0||lane>2)return
    if(id===5){
      if(this.ants[lane])return 'An ant already works here'
      if(this.nectar<15)return 'Need '+Math.ceil(15-this.nectar)+' more nectar'
      this.nectar-=15
      this.ants[lane]={x:0,lane,team:1,load:0}
      this.emit('spawn',this.ants[lane])
    }else if(id===4){
      if(this.cool>0)return 'Sunburst is recharging'
      this.cool=20
      this.emit('sun',{lane})
      for(const u of this.units) if(u.lane===lane&&u.life>0){
        if(u.team<0)this.hit(u,74)
        else this.restore(u,55)
      }
      this.check()
    }else{
      const cost=insects[id].cost
      if(this.nectar<cost)return 'Need '+Math.ceil(cost-this.nectar)+' more nectar'
      this.nectar-=cost
      this.spawn(id,lane)
      this.sent++
    }
  }
  hit(u,n){
    u.life-=n
    u.flash=.13
    if(u.life<=0){
      if(u.team===-1)this.kills++
      if(u.id===7)this.queen=false
      this.emit('down',u)
    }
  }
  restore(u,n){
    const amt=Math.min(n,u.hp-u.life)
    if(amt>0){
      u.life+=amt
      this.emit('heal',u,amt)
    }
  }
  check(){
    if(this.hives[0]<=0)this.result='defeat'
    else if(this.stage.harvest){
      if(this.collected>=this.stage.harvest)this.result='victory'
    }else if(this.stage.rescue){
      if(this.freed.every(Boolean))this.result='victory'
      else if(this.time>=this.stage.rescue)this.result='defeat'
    }else if(this.stage.survive){
      if(this.time>=this.stage.survive)this.result='victory'
    }else if(!this.queen&&this.hives[1]<=0)this.result='victory'
    if(this.result)this.emit('end',this.result)
  }
  wave(){
    const {stage:s,turn:t}=this
    this.spawn(s.order[t%s.order.length],this.lane)
    if(s.double&&(t+1)%s.double===0)this.spawn(4,(this.lane+1)%3)
    this.turn++
    // The next route is telegraphed. The enemy sometimes reinforces a threatened route.
    const pressure=[0,0,0]
    for(const u of this.units)pressure[u.lane]+=u.team*u.life
    const focus=pressure.indexOf(Math.max(...pressure))
    this.lane=this.random()<.4&&pressure[focus]>50?focus:(this.lane+1+Math.floor(this.random()*2))%3
    this.next=s.rate*Math.max(.65,1-this.time/360)
  }
  step(dt=STEP){
    if(this.result)return
    this.time+=dt
    this.nectar=Math.min(120,this.nectar+this.income*dt)
    this.rush=Math.max(0,this.rush-dt)
    this.rushCooldown=Math.max(0,this.rushCooldown-dt)
    this.cool=Math.max(0,this.cool-dt)
    for(const a of this.ants){
      if(!a)continue
      a.x+=dt*(a.load?-158:158)
      if(a.x>=500)a.load=this.flowers[a.lane]===1?14:7
      if(a.x<=0&&a.load){
        this.nectar=Math.min(120,this.nectar+a.load)
        this.collected+=a.load
        this.emit('delivery',a,a.load)
        a.x=a.load=0
      }
    }
    this.next-=dt
    if(this.next<=0)this.wave()
    // Alternate tie priority to keep simultaneous attacks fair.
    const actors=this.units.slice()
    if(Math.floor(this.time*60)%2)actors.reverse()
    for(const u of actors){
      if(u.life<=0)continue
      const boost=u.team===1&&this.rush?1.5:1
      u.wait-=dt*boost
      u.heal-=dt
      u.lunge=Math.max(0,u.lunge-dt)
      u.flash=Math.max(0,u.flash-dt)
      let enemy=null,wounded=null,gap=Infinity,room=Infinity
      for(const v of this.units){
        if(v===u||v.life<=0||v.lane!==u.lane)continue
        const d=(v.x-u.x)*u.team
        if(v.team!==u.team){
          if(Math.abs(d)<gap){gap=Math.abs(d);enemy=v}
        }else{
          if(d>0||(d===0&&v.serial<u.serial))room=Math.min(room,d)
          if(u.id===3&&v.life<v.hp&&Math.abs(d)<205&&(!wounded||v.life/v.hp<wounded.life/wounded.hp))wounded=v
        }
      }
      if(wounded&&u.heal<=0){
        this.restore(wounded,22)
        this.emit('beam',u,wounded)
        u.heal=1.35
      }
      if(enemy&&gap<=u.reach){
        if(u.wait<=0){
          u.wait=u.period
          u.lunge=.23
          this.emit('attack',u,enemy)
          this.hit(enemy,u.dmg)
        }
      }else{
        // Short-range units pass ranged supporters to form a front line.
        const stride=room<53?(u.reach>100?0:.66):1
        u.x+=u.team*u.speed*stride*dt*boost
        if(Math.abs(u.x-500)<32&&this.flowers[u.lane]!==u.team){
          this.flowers[u.lane]=u.team
          this.emit('flower',u)
          if(!this.rushCooldown&&this.flowers.every(f=>f===1)){
            this.rush=6
            this.rushCooldown=18
            this.emit('rush',u)
          }
        }
        if(u.x>=1000&&u.team===1||u.x<=0&&u.team===-1){
          const side=u.team===1?1:0
          if(side===1&&this.stage.rescue){
            this.freed[u.lane]=true
            this.hives[1]=this.freed.filter(f=>!f).length
          }else if(side===0||!(this.stage.survive||this.stage.harvest)){
            this.hives[side]=Math.max(0,this.hives[side]-u.power)
          }else this.nectar=Math.min(120,this.nectar+5)
          u.life=0
          this.emit('base',u)
          if(u.id===7){this.queen=false;this.hives[0]=0}
        }
      }
    }
    this.units=this.units.filter(u=>u.life>0)
    this.check()
  }
}
if(typeof module!=='undefined')module.exports={Match,chapters,skirmish,STEP,insects}
