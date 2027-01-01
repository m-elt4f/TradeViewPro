// Optional opt-in live smoke check. Uses only public market data. Requires Node 22+.
import assert from 'node:assert/strict'
import { setTimeout as sleep } from 'node:timers/promises'

const coins = 'BTC ETH SOL BNB XRP ADA AVAX LINK DOT DOGE LTC BCH UNI AAVE ATOM NEAR SUI'.split(' ')
const pairs = [...coins.map(x => [x,'USD']), ...coins.slice(0,9).map(x => [x,'USDT'])]
const coinbase = pairs.map(p => p.join('-')).filter(p => p !== 'BNB-USDT')
const kraken = pairs.map(p => p.join('/'))
const kr = 'https://api.kraken.com/0/public/'
const cb = 'https://api.exchange.coinbase.com/products/'
const key = ([base,quote]) => (base === 'BTC' ? 'XBT' : base === 'DOGE' ? 'XDG' : base) + quote
const krKeys = {XBTUSD:'XXBTZUSD',ETHUSD:'XETHZUSD',LTCUSD:'XLTCZUSD',XRPUSD:'XXRPZUSD'}
async function get(url) {
  const response = await fetch(url,{signal:AbortSignal.timeout(15000),headers:{'User-Agent':'ApexTrade/1'}})
  assert.equal(response.status,200,url + ' returned ' + response.status)
  const json = await response.json()
  if (url.startsWith(kr)) assert.deepEqual(json.error,[])
  return json
}
function stream(name, url, body) {
  return new Promise((resolve,reject) => {
    const ws = new WebSocket(url)
    let count = 0, subscriptions = 0
    const stop = error => {
      clearTimeout(timer)
      ws.close()
      if (error) reject(error)
      else { console.log(name,subscriptions,'subscribed,',count,'real prints'); resolve() }
    }
    const timer = setTimeout(() => stop(new Error(name+' no valid live prints or incomplete subscriptions')),30000)
    ws.onopen = () => ws.send(JSON.stringify(body))
    ws.onerror = () => stop(new Error(name+' socket failed'))
    ws.onmessage = e => {
      const data = JSON.parse(e.data)
      if (data.type === 'error' || data.success === false) return stop(new Error(JSON.stringify(data)))
      if (data.type === 'subscriptions') subscriptions = data.channels.find(x=>x.name==='matches')?.product_ids.length
      if (data.method === 'subscribe' && data.success) subscriptions++
      const trades = data.type === 'match' ? [data] : data.channel === 'trade' ? data.data : []
      for (const t of trades) if (+t.price>0 && +(t.size??t.qty)>0 && t.trade_id>0 && Date.parse(t.time??t.timestamp)>0) count++
      if (count>=2 && subscriptions === (name==='Coinbase'?coinbase:kraken).length) stop()
    }
  })
}
async function history() {
  const stats = await get(cb+'stats')
  for (const pair of coinbase) assert.ok(+stats[pair]?.stats_24hour?.last>0, pair)
  const ticker = (await get(kr+'Ticker?pair='+pairs.map(key).join(','))).result
  for (const k of pairs.map(key)) assert.ok(+ticker[krKeys[k]??k]?.c[0]>0,k)
  console.log('Verified',coinbase.length+kraken.length,'bulk last prices')
  for (const step of [60,300,900,3600,86400]) {
    const rows = await get(cb+'BTC-USD/candles?granularity='+step)
    assert.ok(rows.length>1 && rows.every(([t,l,h,o,c,v])=>t%step===0&&l>0&&h>=Math.max(o,c)&&l<=Math.min(o,c)&&v>=0))
    await sleep(350)
  }
  const trades = await get(cb+'BTC-USD/trades?limit=1000')
  assert.ok(trades.every(t=>+t.price>0&&+t.size>0&&t.trade_id>0&&Date.parse(t.time)>0) && trades.length>0)
  console.log('Coinbase OHLCV and trade history passed')
  for (const step of [1,5,15,30,60,240,1440]) {
    await sleep(1200)
    const rows = (await get(kr+'OHLC?pair=XBTUSD&interval='+step)).result.XXBTZUSD
    assert.ok(rows.length>1 && rows.every(([t,o,h,l,c,,v])=>t%(step*60)===0&&+l>0&&+h>=Math.max(o,c)&&+l<=Math.min(o,c)&&+v>=0))
  }
  await sleep(1200)
  const prints = (await get(kr+'Trades?pair=XBTUSD')).result.XXBTZUSD
  assert.ok(prints.length>0 && prints.every(t=>+t[0]>0&&+t[1]>0&&t[2]>0&&t[6]>0))
  console.log('Kraken OHLCV and trade history passed')
  if (process.argv.includes('--all')) {
    const failures = []
    for (const id of coinbase) {
      await sleep(350)
      try {
        const candles = await get(cb+id+'/candles?granularity=60')
        assert.ok(candles.length > 0 && candles[0][4]>0,id)
      } catch(e) { failures.push([id,e.message]) }
    }
    for (const k of pairs.map(key)) {
      await sleep(1200)
      try {
        const json = await get(kr+'OHLC?pair='+k+'&interval=1')
        const candles = json.result[krKeys[k]??k]
        assert.ok(candles?.length > 0 && +candles.at(-1)[4]>0,k+' returned '+Object.keys(json.result))
      } catch(e) { failures.push([k,e.message]) }
    }
    assert.deepEqual(failures,[])
    console.log('All 51 mapped history feeds passed')
  }
}
const checks = await Promise.allSettled([
  history(),
  stream('Coinbase','wss://ws-feed.exchange.coinbase.com',{type:'subscribe',product_ids:coinbase,channels:['matches','heartbeat']}),
  stream('Kraken','wss://ws.kraken.com/v2',{method:'subscribe',params:{channel:'trade',symbol:kraken,snapshot:false}})
])
for (const check of checks) if(check.status==='rejected'){console.error(check.reason);process.exitCode=1}
