// Run with node --test test.cjs. No browser or dependencies required.
const {test}=require('node:test')
const assert=require('node:assert/strict')
const {Match,chapters,skirmish,STEP}=require('./simulation.js')
const run=(game,seconds)=>{
  for(let i=0;i<Math.round(seconds/STEP)&&!game.result;i++)game.step()
}

test('each path supports one Ant that returns a real nectar delivery',()=>{
  const g=new Match(chapters[1])
  for(const path of [0,1,2])g.deploy(5,path)
  assert.equal(g.nectar,20)
  assert.match(g.deploy(5,1),/already/)
  assert.equal(g.nectar,20)
  run(g,6.5)
  assert.equal(g.collected,21)
  assert.ok(g.nectar>60&&g.nectar<61)
  run(g,34)
  assert.equal(g.result,'victory')
})
test('cooldown, affordability and an empty path never duplicate attacks',()=>{
  const g=new Match(chapters[0])
  g.deploy(1,0);g.deploy(1,0)
  assert.match(g.deploy(0,0),/Need/)
  g.deploy(4,1)
  assert.equal(g.kills,1)
  assert.match(g.deploy(4,1),/recharging/)
  run(g,20.1)
  assert.equal(g.cool,0)
  assert.equal(g.units.filter(u=>u.life<=0).length,0)
})
test('the Queen reaching the hive ends the match and the result fires once',()=>{
  let ends=0
  const g=new Match(skirmish(2,2),e=>{if(e==='end')ends++},()=>.5)
  run(g,90)
  assert.equal(g.result,'defeat')
  assert.equal(g.hives[0],0)
  const time=g.time
  g.deploy(0,1);g.step()
  assert.equal(g.time,time)
  assert.equal(ends,1)
})
test('a fresh battle has no shared progression or cooldown state',()=>{
  const a=new Match(chapters[6])
  a.deploy(4,0);a.deploy(5,2)
  const b=new Match(chapters[6])
  assert.equal(b.nectar,65)
  assert.equal(b.cool,0)
  assert.deepEqual(b.ants,[null,null,null])
  assert.deepEqual(b.flowers,[-1,-1,-1])
})
// Exercise campaign progression through legal deployments, without writing state.
function play(stage,seed){
  const g=new Match(stage,()=>{},()=>((seed=seed*16807%2147483647)/2147483647))
  let turn=0
  for(let seconds=0;seconds<155&&!g.result;seconds++){
    if(turn<3){if(!g.deploy(5,turn))turn++}
    else{
      const track=[1,0,2][Math.floor(turn/3-1)%3]
      if(!g.deploy([1,2,3][turn%3],track))turn++
    }
    const danger=g.units.filter(u=>u.team===-1).sort((a,b)=>a.x-b.x)[0]
    if(!g.cool&&danger&&danger.x<418)g.deploy(4,danger.lane)
    run(g,1)
  }
  return g
}
for(const s of chapters)test(s.name+' can be completed',()=>{
  for(let seed=0;seed<12;seed++){
    const g=play(s,129217*seed+453)
    if(g.result!=='victory')continue
    if(s.survive)assert.ok(g.time>=s.survive)
    if(s.rescue)assert.ok(g.freed.every(Boolean)&&g.time<=s.rescue)
    if(s.harvest)assert.ok(g.collected>=s.harvest)
    if(s.boss)assert.ok(!g.queen&&g.hives[1]===0)
    return
  }
  assert.fail('No successful route found for '+s.name)
})
