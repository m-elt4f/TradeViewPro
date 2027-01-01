// Run with Node 22+. Independent, opt-in public feed check. Nothing is written to disk.
// Swift behavior is covered by MarketFeedTests. This checks live exchange inputs.
import assert from 'node:assert/strict'
import { setTimeout as sleep } from 'node:timers/promises'
const intervals = ['1s','1m','3m','5m','15m','30m','45m','1h','2h','4h','1D','1W','1M']
const widths = [1,60,180,300,900,1800,2700,3600,7200,14400,86400,604800,0]
const coinbase = {
  name:'Coinbase', endpoint:'wss://ws-feed.exchange.coinbase.com',
  message:{type:'subscribe',product_ids:['BTC-USD'],channels:['matches','heartbeat']},
  steps:[0,60,60,300,900,900,900,3600,3600,3600,86400,86400,86400],
  async bars(step) {
    const url = 'https://api.exchange.coinbase.com/products/BTC-USD/'
    const data = await get(url+(step?'candles?granularity='+step:'trades?limit=1000'))
    return step ? data.map(([t,l,h,o,c,v])=>[t,o,h,l,c,v]).reverse() :
      data.reverse().map(t=>execution(Date.parse(t.time)/1000,+t.price,+t.size))
  },
  decode(x) { return x.type==='match' ? [x] : [] }
}
const kraken = {
  name:'Kraken', endpoint:'wss://ws.kraken.com/v2',
  message:{method:'subscribe',params:{channel:'trade',snapshot:false,symbol:['BTC/USD']}},
  steps:[0,1,1,5,15,30,15,60,60,240,1440,1440,1440],
  async bars(step) {
    const url='https://api.kraken.com/0/public/'
    const data=await get(url+(step?'OHLC?pair=XBTUSD&interval='+step:'Trades?pair=XBTUSD'))
    assert.deepEqual(data.error,[])
    return step ? data.result.XXBTZUSD.map(([t,o,h,l,c,,v])=>[t,+o,+h,+l,+c,+v]) :
      data.result.XXBTZUSD.map(([p,v,t])=>execution(t,+p,+v))
  },
  decode(x) { return x.channel==='trade' && x.type==='update' ? x.data : [] }
}
async function get(url) {
  const r=await fetch(url,{signal:AbortSignal.timeout(15000),headers:{'User-Agent':'ApexTrade/1'}})
  assert.equal(r.status,200)
  return await r.json()
}
function execution(t,p,v) { return [t,p,p,p,p,v] }
function bucket(time,idx) {
  if(idx===12) {
    const d=new Date(time*1000)
    return Date.UTC(d.getUTCFullYear(),d.getUTCMonth(),1)/1000
  }
  const anchor=idx===11 ? 345600 : 0 // Monday 00:00 UTC
  return anchor+Math.floor((time-anchor)/widths[idx])*widths[idx]
}
function append(previous,bar,idx) {
  const [t,o,h,l,c,v]=bar, start=bucket(t,idx)
  assert.ok(bar.every(Number.isFinite) && l>0 && l<=Math.min(o,c) && h>=Math.max(o,c) && v>=0)
  if (!previous || previous[0]<start) return [start,o,h,l,c,v]
  assert.equal(previous[0],start)
  return [start,previous[1],Math.max(previous[2],h),Math.min(previous[3],l),c,previous[5]+v]
}
async function verify(feed) {
  const series=[]
  for (const step of new Set(feed.steps)) {
    const data=await feed.bars(step)
    assert.ok(data.length>0)
    for (let i=0;i<intervals.length;i++) if (step===feed.steps[i]) {
      series[i]=data.reduce((last,bar)=>append(last,bar,i),null)
    }
    await sleep(feed===kraken ? 1200 : 350)
  }
  assert.equal(series.filter(Boolean).length,13)
  let lastId=-1, total=0
  for(let pass=0;pass<2;pass++) {
    if (pass) await sleep(1200)
    await new Promise((resolve,reject)=>{
      let firstSecond
      const ws=new WebSocket(feed.endpoint)
      const timer=setTimeout(()=>stop(new Error(feed.name+' timed out waiting for trades')),35000)
      function stop(error) {
        clearTimeout(timer)
        ws.onmessage=null
        ws.close()
        if (error) reject(error)
        else resolve()
      }
      ws.onopen=()=>ws.send(JSON.stringify(feed.message))
      ws.onerror=()=>stop(new Error(feed.name+' socket failure'))
      ws.onmessage=e=>{
        try {
          for(const t of feed.decode(JSON.parse(e.data))) {
            if(t.trade_id<=lastId) continue
            lastId=t.trade_id
            const time=Date.parse(t.time??t.timestamp)/1000, p=+t.price, size=+(t.size??t.qty)
            assert.ok(time>0 && size>0)
            firstSecond??=Math.floor(time)
            for (let i=0;i<series.length;i++) {
              const bar=append(series[i],execution(time,p,size),i)
              assert.equal(bar[4],p)
              assert.ok(bar[2]>=p && bar[3]<=p && bar[5]>=size)
              series[i]=bar
            }
            total++
            if (Math.floor(time)>firstSecond) return stop()
          }
        } catch(error){ stop(error) }
      }
    })
  }
  console.log(feed.name,total,'live executions, 2 connections. History and live close verified for',intervals.join(' '))
}
await Promise.all([verify(coinbase),verify(kraken)])
