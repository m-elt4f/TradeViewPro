import assert from 'node:assert/strict'
import {randomBytes} from 'node:crypto'
import {Miniflare} from 'miniflare'
import {keyed} from './gate.mjs'
const key=randomBytes(32).toString('hex')
const code=randomBytes(12).toString('hex')
const config={key,invites:{[keyed(key,code)]:{id:'fixture',until:Date.now()+60000}}}
const mf = new Miniflare({
  modules:true,scriptPath:'worker.mjs',
  compatibilityDate:'2026-01-01',compatibilityFlags:['nodejs_compat'],
  bindings:{INVITES:JSON.stringify(config)},
  durableObjects:{GATE:{className:'Gate',useSQLite:true}}
})
async function send(path,value){
 const body=JSON.stringify(value)
 return mf.dispatchFetch('https://test.invalid/'+path,{method:'POST',body,
   headers:{'content-type':'application/json','cf-connecting-ip':'192.0.2.4'}})
}
try {
 const valid=await send('activate',{code})
 assert.equal(valid.status,200)
 const {token}=await valid.json()
 assert.equal((await send('validate',{token})).status,200)
 assert.equal((await send('logout',{token})).status,200)
 assert.equal((await send('validate',{token})).status,401)
 assert.equal((await send('activate',{code:'wrong'})).status,401)
 for(let i=0;i<6;i++)await send('activate',{code:'wrong'})
 assert.equal((await send('activate',{code})).status,429)
 console.log('Worker and SQLite session integration passed')
} finally { await mf.dispose() }
