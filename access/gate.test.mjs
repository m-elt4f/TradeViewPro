import test from 'node:test'
import assert from 'node:assert/strict'
import {fixture} from './local.mjs'
import {handle,keyed} from './gate.mjs'
test('case, whitespace, expiration, revocation, hashed sessions, admin isolation and limits',async()=>{
 const {config,sql,add}=fixture()
 const post=(path,body,time=100)=>handle(new Request('https://test.invalid/'+path,{method:'POST',body:JSON.stringify(body),headers:{'content-length':'120'}}),'local',config,sql,time)
 const code='Sample Only'
 add(code,500)
 for(const wrong of ['sample only','SampleOnly',code+' ']) assert.equal((await post('activate',{code:wrong})).status,401)
 const {token}=await (await post('activate',{code})).json()
 assert.equal(token.length,64)
 assert.notEqual(sql('SELECT hash FROM sessions')[0].hash,token)
 assert.equal((await post('validate',{token})).status,200)
 assert.equal((await post('admin',{token})).status,404)
 delete config.invites[keyed(config.key,code)]
 assert.equal((await post('validate',{token})).status,401)
 add(code,500)
 assert.equal((await post('validate',{token})).status,401)
 const issued=await (await post('activate',{code})).json()
 assert.equal((await post('validate',{token:issued.token},501)).status,401)
 assert.equal((await post('activate',{code},501)).status,401)
 for(let i=0;i<2;i++)await post('activate',{code:'bad'},502)
 assert.equal((await post('activate',{code},503)).status,429)
 assert.equal((await post('activate',{code},700000)).status,401)
})
